from __future__ import annotations

from collections.abc import Callable
from dataclasses import dataclass, replace

from pglast import ast
from pglast.enums import (
    A_Expr_Kind,
    BoolExprType,
    JoinType,
    JsonExprOp,
    MinMaxOp,
    SetOperation,
    SQLValueFunctionOp,
    SubLinkType,
    XmlExprOp,
)

from .catalog import SYSTEM_COLUMNS, Catalog, PGKey, Table
from .exception import Unsupported
from .structures.scope import *


def build_scope(stmt: ast.SelectStmt, catalog: Catalog) -> Scope:
    return ScopeBuilder(catalog, stmt).build()


@dataclass(frozen=True, slots=True)
class Namespace:
    """the names a query can read at one point"""

    builder: ScopeBuilder
    rels: dict[str, int]
    qualnames: dict[tuple[str, str], int]
    cols: tuple[tuple[str, Attr], ...]
    outer: Namespace | None

    @classmethod
    def empty(cls, builder: ScopeBuilder, outer: Namespace | None) -> Namespace:
        return cls(builder, {}, {}, (), outer)

    def __add__(self, other: Namespace) -> Namespace:
        rels, qualnames = self.rels | other.rels, self.qualnames | other.qualnames
        cols = self.cols + other.cols
        return Namespace(self.builder, rels, qualnames, cols, self.outer)

    def find(self, f: Callable[[Namespace], Attr | None]) -> ast.Var | None:
        crossed: list[Scope] = []
        level = self

        while level is not None:
            if (found := f(level)) is not None:
                for scope in crossed:
                    scope.is_correlated_subquery = True
                return found.node(len(crossed))

            crossed.append(level.builder.scope)
            level = level.outer

    def up(self, levels: int) -> Namespace:
        if self.outer is not None and levels > 0:
            return self.outer.up(levels - 1)
        return self

    def col(self, key: tuple[str, ...]):
        found = None
        match key:
            case (col,):
                found = self.find(lambda ns: ns._c1(col))
                if found is None:
                    found = self.find(lambda ns: ns._r1(col))
            case (alias, col):
                found = self.find(lambda ns: ns._c2(alias, col))
            case (schema, table, col) | (_, schema, table, col):
                found = self.find(lambda ns: ns._c3(schema, table, col))

        if found is None:
            raise Unsupported(f"column {'.'.join(key)}")
        return found

    def row(self, key: tuple[str, ...]) -> ast.Var | None:
        match key:
            case (name,):
                return self.find(lambda ns: ns._r1(name))
            case (schema, table) | (_, schema, table):
                return self.find(lambda ns: ns._r2(schema, table))
        return None

    def _c1(self, col: str):
        "col"
        found = next((a for c, a in self.cols if c == col), None)
        if found is None:
            systems = (self._system(n, col) for n in self.rels.values())
            found = next((a for a in systems if a is not None), None)
        return found

    def _c2(self, alias: str, col: str):
        "(alias,col)"
        n = self.rels.get(alias)
        return None if n is None else self._attr(n, col, f"{alias}.{col}")

    def _c3(self, schema: str, table: str, col: str):
        "(schema,table,col)"
        n = self.qualnames.get((schema, table))
        written = f"{schema}.{table}.{col}"
        return None if n is None else self._attr(n, col, written)

    def _r1(self, name: str) -> Attr | None:
        "row"
        n = self.rels.get(name)
        return None if n is None else Attr(n, 0)

    def _r2(self, schema: str, table: str) -> Attr | None:
        "(schema,table)"
        n = self.qualnames.get((schema, table))
        return None if n is None else Attr(n, 0)

    def _attr(self, n: int, column: str, written: str) -> Attr:
        names = self.builder.scope.from_items[n - 1].colnames
        if column not in names:
            if (system := self._system(n, column)) is not None:
                return system
            raise Unsupported(f"column {written}")
        return Attr(n, names.index(column) + 1)

    def _system(self, n: int, column: str) -> Attr | None:
        if column in SYSTEM_COLUMNS and isinstance(
            self.builder.scope.from_items[n - 1].source, Table
        ):
            return Attr(n, -1 - SYSTEM_COLUMNS.index(column))
        return None


@dataclass(frozen=True, slots=True)
class Writer:
    """rewrite a node from RawTree"""

    namespace: Namespace

    def rewrite(self, node: ast.Node) -> ast.Node:
        match node:
            case ast.ColumnRef():
                return self._transform(node)
            # ARRAY(SELECT ...) is never NULL: the engine doesn't read it
            case ast.SubLink(subLinkType=SubLinkType.ARRAY_SUBLINK):
                return node
            # the test is the outer query's: in x IN (SELECT ...), x is read outside
            case ast.SubLink(subselect=ast.SelectStmt() as query):
                if node.testexpr is not None:
                    node.testexpr = self.rewrite(node.testexpr)
                self.namespace.builder.subquery(query, self.namespace)
                return node
            # (u).email, u a FROM item's whole row: the column u.email, then any steps
            case ast.A_Indirection(
                arg=ast.ColumnRef(fields=(ast.String(sval=str() as name),)),
                indirection=(ast.String(sval=str() as field), *rest),
            ) if self.namespace.col((name,)).varattno == 0:
                column = self.namespace.col((name, field))
                return (
                    self.rewrite(ast.A_Indirection(arg=column, indirection=tuple(rest)))
                    if rest
                    else column
                )
            # (u.*).email, (public.users.*).email: the same column, as PostgreSQL reads it
            case ast.A_Indirection(
                arg=ast.ColumnRef(fields=(*qualifiers, ast.A_Star())),
                indirection=(ast.String(sval=str() as field), *rest),
            ):
                # the column u.f: the qualifiers, then the field
                column = self.namespace.col((*(q.sval for q in qualifiers), field))
                return (
                    self.rewrite(ast.A_Indirection(arg=column, indirection=tuple(rest)))
                    if rest
                    else column
                )

            case _:
                for name in node:
                    value = getattr(node, name)
                    if (new := self._new_val(value)) is not value:
                        setattr(node, name, new)
                return node

    def _new_val(self, value: object) -> object:
        match value:
            case ast.Node():
                return self.rewrite(value)
            case tuple():
                new = tuple(self._new_val(x) for x in value)
                return new if any(a is not b for a, b in zip(new, value)) else value
            case _:
                return value

    def _transform(self, ref: ast.ColumnRef) -> ast.Var | ast.A_Indirection:
        match ref.fields:
            # t.* (or schema.table.*) outside a select list: every column of t's row,
            # (row).*, kept apart from the whole row t since PostgreSQL expands it in
            # ROW(t.*): SELECT row_to_json(u.*) FROM users u
            case (*qualifiers, ast.A_Star()) if (
                row := self.namespace.row(tuple(q.sval for q in qualifiers))
            ) is not None:
                return ast.A_Indirection(arg=row, indirection=(ast.A_Star(),))
            case (*qualifiers, ast.A_Star()):
                raise Unsupported(
                    f"{'.'.join(q.sval for q in qualifiers)}.* outside a select list"
                )

            case _:
                return self.namespace.col(tuple(f.sval for f in ref.fields or ()))


class ScopeBuilder:
    def __init__(
        self,
        catalog: Catalog,
        stmt: ast.SelectStmt,
        outer: Namespace | None = None,
        ctes: Ctes = (),
    ):
        self.catalog = catalog
        self.scope = Scope.empty(stmt)
        self.outer = outer
        self.ctes = ctes

    def build(self) -> Scope:
        stmt = self.scope.stmt
        if stmt.withClause is not None:
            self._with(stmt.withClause)
        # placeholder: VALUES, as a statement or in FROM (a DerivedTable whose source is a
        # VALUES statement): its scope will carry the rows
        if stmt.valuesLists:
            raise Unsupported("VALUES")

        if stmt.op is not SetOperation.SETOP_NONE:
            left, right = (
                self.child(stmt.larg, self.outer),  # type: ignore
                self.child(stmt.rarg, self.outer),  # type: ignore
            )
            return Scope.setop(stmt, left, right)

        return self.select()

    def child(self, stmt: ast.SelectStmt, outer: Namespace | None) -> Scope:
        return type(self)(self.catalog, stmt, outer, self.ctes).build()

    def subquery(self, stmt: ast.SelectStmt, namespace: Namespace) -> Scope:
        scope = self.child(stmt, namespace)
        self.scope.subquery_scopes.append(scope)
        return scope

    def select(self) -> Scope:
        namespace = self._from()
        self._project(namespace)
        stmt = self.scope.stmt
        if stmt.whereClause is not None:
            stmt.whereClause = Writer(namespace).rewrite(stmt.whereClause)
        return self.scope

    def _with(self, clause: ast.WithClause) -> None:
        defined: dict[str, WithQuery] = {}
        self.ctes = (defined, *self.ctes)
        for cte in clause.ctes or ():
            scope = self.child(cte.ctequery, self.outer)
            # WITH c(x, y) renames the query's columns, as an alias would
            colnames = _renamed(scope.colnames, cte.aliascolnames or ())
            defined[cte.ctename] = WithQuery(scope, colnames)

    def _from(self) -> Namespace:
        stmt = self.scope.stmt
        namespace = Namespace.empty(self, self.outer)
        items: list[ast.Node] = list(stmt.fromClause or ())
        for i, item in enumerate(items):
            items[i], names = self._join(item, namespace)
            namespace += names
        stmt.fromClause = tuple(items) or None  # rewrite
        return namespace

    def _join(self, item: ast.Node, namespace: Namespace) -> tuple[ast.Node, Namespace]:
        match item:
            case ast.JoinExpr(larg=ast.Node() as l, rarg=ast.Node() as r):
                # a join alias hides or adds names: not resolved
                if item.alias is not None or item.join_using_alias is not None:
                    raise Unsupported("JOIN with an alias")
                item.larg, left = self._join(l, namespace)
                item.rarg, right = self._join(r, namespace + left)
                using = [n.sval for n in item.usingClause or ()]
                # NATURAL: the columns both sides have, in the left side's order
                if item.isNatural:
                    right_names = {n for n, _ in right.cols}
                    using = [n for n, _ in left.cols if n in right_names]
                if using:
                    return item, self._using(item, using, left, right)
                if item.quals is not None:
                    item.quals = Writer(left + right).rewrite(item.quals)
                return item, left + right

            case ast.RangeVar(relname=str() as name):
                return self._table(item, name)

            case ast.RangeTableSample(
                relation=ast.RangeVar(relname=str() as name) as rv
            ):
                item.relation, ns = self._table(rv, name)
                return item, ns

            case ast.RangeSubselect(
                subquery=ast.SelectStmt() as query, lateral=bool() as lateral
            ):
                scope = self.child(query, namespace if lateral else self.outer)
                # without alias (PostgreSQL 16+), its columns can only be read
                # unqualified: SELECT x FROM (SELECT 1 AS x)
                source = DerivedTable(scope, lateral)
                return self._add_item(item, "?subquery", scope.colnames, source)

            # placeholder: a function in FROM, a FromItem whose source will carry its calls,
            # LATERAL, WITH ORDINALITY; its names wait for the function work
            case ast.RangeFunction():
                raise Unsupported("FROM a function")

        raise Unsupported(f"FROM {type(item).__name__}")

    def _table(self, rv: ast.RangeVar, name: str) -> tuple[ast.Node, Namespace]:
        if rv.schemaname is None:
            query = next((ctes[name] for ctes in self.ctes if name in ctes), None)
            if query is not None:
                return self._add_item(rv, name, query.colnames, Cte(query.scope))

        source = self.catalog.source(PGKey((rv.schemaname, name)))
        if source is None:  # a sequence, a system catalog...
            raise Unsupported(f"Unknown source {(rv.schemaname, name)}")
        node, namespace = self._add_item(rv, name, tuple(source.columns), source)
        if rv.alias is not None:
            return node, namespace
        # schema.table.column reads a table written without alias, wherever the search
        # path found it: SELECT public.users.email FROM users
        qualnames = {(source.ns, source.name): namespace.rels[name]}
        return node, replace(namespace, qualnames=qualnames)

    def _add_item(
        self,
        node: ast.RangeVar | ast.RangeSubselect,
        default: str,
        names: tuple[str, ...],
        source: Source,
    ) -> tuple[ast.Node, Namespace]:

        match node.alias:
            case ast.Alias(aliasname=str() as name, colnames=colnames):
                names = _renamed(names, colnames or ())
            case _:
                name = default
        self.scope.from_items.append(FromItem(name, names, source))
        n = len(self.scope.from_items)
        cols = tuple((c, Attr(n, i)) for i, c in enumerate(names, start=1))
        namespace = Namespace(self, {name: n}, {}, cols, self.outer)
        return ast.RangeTblRef(rtindex=n), namespace

    def _using(
        self, join: ast.JoinExpr, using: list[str], left: Namespace, right: Namespace
    ) -> Namespace:

        # PostgreSQL checked that each side has one column of each name: read by name
        left_cols, right_cols = dict(left.cols), dict(right.cols)
        pairs = [(left_cols[k], right_cols[k]) for k in using]
        equals = [
            ast.A_Expr(
                kind=A_Expr_Kind.AEXPR_OP,
                name=(ast.String(sval="="),),
                lexpr=a.node(0),
                rexpr=b.node(0),
            )
            for a, b in pairs
        ]
        join.quals = (
            equals[0]
            if len(equals) == 1
            else ast.BoolExpr(boolop=BoolExprType.AND_EXPR, args=tuple(equals))
        )
        # each k merged: the left column, the right one for RIGHT JOIN, both for FULL
        match join.jointype:
            case JoinType.JOIN_RIGHT:
                merged = [b.node(0) for _, b in pairs]
            case JoinType.JOIN_FULL:
                merged = [
                    ast.CoalesceExpr(args=(a.node(0), b.node(0))) for a, b in pairs
                ]
            case _:
                merged = [a.node(0) for a, _ in pairs]
        # numbered after its sides' items, as PostgreSQL's join range table entry
        self.scope.from_items.append(
            FromItem("?join", tuple(using), UsingJoin(tuple(merged)))
        )
        join.rtindex = n = len(self.scope.from_items)
        cols = tuple((k, Attr(n, i)) for i, k in enumerate(using, start=1))
        rest = tuple(c for c in left.cols + right.cols if c[0] not in using)
        return replace(left + right, cols=(*cols, *rest))

    def _project(self, namespace: Namespace):
        targets: list[ast.ResTarget] = []
        for target in self.scope.stmt.targetList or ():
            match target.val:
                # *: FROM's columns, a USING column once. In
                # SELECT * FROM users u JOIN teams t USING (team_id): team_id, then u's
                # id and email, then t's name
                case ast.ColumnRef(fields=(ast.A_Star(),)):
                    targets += (
                        ast.ResTarget(name=n, val=c.node(0)) for n, c in namespace.cols
                    )
                # u.*, public.users.*: the columns of that FROM item
                case ast.ColumnRef(fields=(*names, ast.A_Star())):
                    targets += _item_star(namespace, tuple(n.sval for n in names))
                # (c).*: one column per field of c's composite type, which isn't looked
                # up here; read as one column, it would hand the engine a wrong column
                # list: SELECT (u).* FROM users u
                case ast.A_Indirection(indirection=(*_, ast.A_Star())):
                    raise Unsupported("(c).* in a select list")
                case ast.Node() as val:
                    rewritten = Writer(namespace).rewrite(val)
                    # named after val as written (a column inside it now a Var, named by
                    # its FROM item), once its subqueries are built
                    name = target.name or colname(val, namespace)
                    targets.append(ast.ResTarget(name=name, val=rewritten))
        self.scope.stmt.targetList = tuple(targets) or None


_CALL_NAMES: dict[type[ast.Node], str] = {
    ast.A_ArrayExpr: "array",
    ast.RowExpr: "row",
    ast.CoalesceExpr: "coalesce",
    ast.GroupingFunc: "grouping",
    ast.XmlSerialize: "xmlserialize",
    ast.JsonParseExpr: "json",
    ast.JsonScalarExpr: "json_scalar",
    ast.JsonSerializeExpr: "json_serialize",
    ast.JsonObjectConstructor: "json_object",
    ast.JsonArrayConstructor: "json_array",
    ast.JsonArrayQueryConstructor: "json_array",
    ast.JsonObjectAgg: "json_objectagg",
    ast.JsonArrayAgg: "json_arrayagg",
}


def colname(e: ast.Node, namespace: Namespace) -> str:
    return _colname(e, namespace)[0] or "?column?"


def _colname(e: ast.Node, namespace: Namespace) -> tuple[str | None, int]:
    match e:
        case ast.ColumnRef(fields=fields):
            names = [f.sval for f in fields or () if isinstance(f, ast.String)]
            return (names[-1], 2) if names else (None, 0)
        case ast.Var(
            varno=int() as n, varattno=int() as attno, varlevelsup=int() as up
        ):
            if attno < 0:
                return SYSTEM_COLUMNS[-1 - attno], 2
            item = namespace.up(up).builder.scope.from_items[n - 1]
            return (item.colnames[attno - 1] if attno else item.name), 2
        case ast.A_Indirection(arg=ast.Node() as arg, indirection=steps):  # (c).f, a[1]
            names = [s.sval for s in steps or () if isinstance(s, ast.String)]
            return (names[-1], 2) if names else _colname(arg, namespace)
        case ast.FuncCall(funcname=(*_, ast.String(sval=name))):
            return name, 2
        case ast.A_Expr(kind=A_Expr_Kind.AEXPR_NULLIF):
            return "nullif", 2
        case ast.TypeCast(
            arg=ast.Node() as arg, typeName=ast.TypeName(names=(*_, ast.String(sval=t)))
        ):
            name, strength = _colname(arg, namespace)
            return (name, strength) if strength > 1 else (t, 1)
        case ast.CollateClause(arg=ast.Node() as arg):
            return _colname(arg, namespace)
        case ast.CaseExpr(defresult=ast.Node() as default):  # its ELSE's, if its own
            name, strength = _colname(default, namespace)
            return (name, strength) if strength > 1 else ("case", 1)
        case ast.CaseExpr():  # no ELSE
            return "case", 1
        case ast.SubLink(
            subLinkType=SubLinkType.EXPR_SUBLINK, subselect=ast.SelectStmt() as query
        ):
            subqueries = namespace.builder.scope.subquery_scopes
            sub = next(s for s in subqueries if s.stmt is query)
            return sub.colnames[0], 2
        case ast.SubLink(subLinkType=SubLinkType.EXISTS_SUBLINK):
            return "exists", 2
        case ast.SubLink(subLinkType=SubLinkType.ARRAY_SUBLINK):
            return "array", 2
        # x IS DOCUMENT is an operator: no name
        case ast.XmlExpr(op=XmlExprOp.IS_DOCUMENT):
            return None, 0
        case (
            ast.MinMaxExpr(op=MinMaxOp() as op)
            | ast.SQLValueFunction(op=SQLValueFunctionOp() as op)
            | ast.XmlExpr(op=XmlExprOp() as op)
            | ast.JsonFuncExpr(op=JsonExprOp() as op)
        ):
            name = op.name.removeprefix("IS_").removeprefix("SVFOP_")
            return name.removesuffix("_N").removesuffix("_OP").lower(), 2
        case _ if type(e) in _CALL_NAMES:
            return _CALL_NAMES[type(e)], 2
    return None, 0


def _renamed(
    names: tuple[str, ...], aliases: tuple[ast.String, ...]
) -> tuple[str, ...]:
    """names, the first ones renamed by an alias column list: t AS a(x, y), WITH c(x, y)"""
    written = tuple(c.sval for c in aliases if c.sval is not None)
    return written + names[len(written) :]


def _item_star(namespace: Namespace, written: tuple[str, ...]) -> list[ast.ResTarget]:
    match namespace.row(written):
        case ast.Var(varno=int() as n, varlevelsup=int() as up):
            names = namespace.up(up).builder.scope.from_items[n - 1].colnames
            return [
                ast.ResTarget(name=c, val=Attr(n, i).node(up))
                for i, c in enumerate(names, start=1)
            ]
        case _:
            raise Unsupported(f"{'.'.join(written)}.*")
