from __future__ import annotations

import logging
from functools import reduce
from typing import cast

from sqlforge.introspection.structures import Oid
from sqlforge.tree.enums import CmdType, GroupingSetKind, RTEKind
from sqlforge.tree.nodes import (
    Expr,
    FuncExpr,
    JoinExpr,
    Query,
    RangeTblEntry,
    RangeTblRef,
    SetOperationStmt,
    TableFunc,
)

from . import transfer as t
from .catalog import Catalog, Table, View
from .context import Context, Formula, Kind
from .evaluation import Env, Evaluator, Notebook
from .exception import Unsupported
from .structures.relation import Group, Relation, Row, Subquery, Template
from .structures.value import Opaque

logger = logging.getLogger(__name__)


class ScopedAnalyzer:
    def __init__(self, analyzer: Analyzer, query: Query, outer: Env | None):
        self.analyzer = analyzer
        self.query = query
        self.outer = outer
        self.ctx = analyzer.ctx
        self.side: list[Formula] = []
        self.catalog = self.analyzer.catalog
        self.notebook: Notebook = Notebook(self.ctx, self.catalog)
        self._cte_cache: dict[str, Template] = {}

    def env(self, row: Row) -> Env:
        return Env(self, row, self.outer)

    def analyse(self) -> Relation:
        if self.query.commandType != CmdType.CMD_SELECT:
            raise Unsupported("DML is not read yet")
        match self.query.setOperations:
            case SetOperationStmt() as op:
                return self.setop(op)
            case _:
                return self.select()

    def setop(self, arm: SetOperationStmt | RangeTblRef) -> Relation:
        match arm:
            case SetOperationStmt(larg=l, rarg=r, lcasts=lc, rcasts=rc):
                return t.setop(arm, self.arm(l, lc), self.arm(r, rc))
            case RangeTblRef(rtindex=n):
                side = cast(Query, (self.query.rtable or ())[n - 1].subquery)
                return self.child(side, self.env(Row.unit(self.ctx)))

    def arm(
        self, arm: SetOperationStmt | RangeTblRef, casts: tuple[Expr, ...] | None
    ) -> Relation:
        """arm analyzed in two stages, rel then cast"""
        relation = self.setop(arm)
        varno = arm.rtindex if isinstance(arm, RangeTblRef) else 0
        names = tuple(e.resname or "" for e in self.query.targetList or ())
        ev = Evaluator(self.env(relation.unstored(varno, names)))
        return Relation.from_cols(
            self.ctx, tuple(ev.eval(e) for e in casts or ()), relation.invariant
        )

    def child(self, stmt: Query, outer: Env | None):
        """
        Analyse a child query
                Params:
                    stmt: child to analyse, parent is paused and wait for the analysis
                    outer: the env you want the child to look for external column
        """
        try:
            return type(self)(self.analyzer, stmt, outer).analyse()
        except Unsupported:
            targets = (
                stmt.targetList
                if stmt.commandType == CmdType.CMD_SELECT
                else stmt.returningList
            )
            return Relation.from_shapes(
                self.ctx,
                (self.catalog.shape_of(t.expr) for t in targets or () if not t.resjunk),
                self.ctx.true,
            )

    def select(self) -> Relation:
        row = self._from()
        row = self._where(row)
        row = self._group_by(row)
        row = self._having(row)
        return self._project(row)

    def _from(self):
        row = Row.unit(self.ctx)
        env = self.env(row)
        for item in self.query.jointree.fromlist or ():
            row = row.cross(self._join(item, env.extend(row)))
        return row

    def _join(self, expr: JoinExpr | RangeTblRef, env: Env) -> Row:
        """
        Rules:

        - JOIN is left-associative and binds tighter than the comma: PostgreSQL's tree
          says it, a, b RIGHT JOIN c is (a, (b RIGHT JOIN c)) and a is never padded
        - a LATERAL item sees every FROM item on its left; an ON sees only its two operands.
        """
        match expr:
            case JoinExpr(larg=l, rarg=r, quals=on):
                left = self._join(l, env)
                right = self._join(r, env.extend(left))
                if on is not None:
                    t_on = Evaluator(env.bind(left.cross(right))).pred(on).t
                else:
                    t_on = self.ctx.true
                row = t.join(self.ctx, expr, left, right, t_on)

                return row.cross(self.source(expr.rtindex, env.bind(row)))

            case RangeTblRef(rtindex=n):
                return self.source(n, env)

    def _where(self, row: Row):
        where = self.query.jointree.quals
        if where is None:
            return row
        t_where = Evaluator(self.env(row)).pred(where).t
        return row.filter(t_where)

    def _group_by(self, row: Row) -> Row | Group:
        q = self.query
        if any(
            g.kind != GroupingSetKind.GROUPING_SET_EMPTY for g in q.groupingSets or ()
        ):
            raise Unsupported("grouping sets are not read yet")
        # group by
        if q.groupClause:
            env = self.env(row)
            for n, rte in enumerate(q.rtable or (), start=1):
                if rte.rtekind == RTEKind.RTE_GROUP:
                    row = row.cross(self.source(n, env))
            return row.group(self.ctx.false)
        # no grouping: a row is an input row
        if not (q.hasAggs or q.havingQual is not None or q.groupingSets):
            return row
        # plain aggregate
        return row.group(self.ctx.fresh(Kind.EMPTY))

    def _having(self, row: Row) -> Row:
        having = self.query.havingQual
        if having is None:
            return row
        return row.filter(Evaluator(self.env(row)).pred(having).t)

    def _project(self, row: Row) -> Relation:
        ev = Evaluator(self.env(row))
        columns = tuple(
            ev.eval(target.expr)
            for target in self.query.targetList or ()
            if not target.resjunk
        )
        match self.query.set_returning:
            case ():
                out = row.invariant
            case calls:
                out = row.filter(
                    Evaluator(self.env(row)).any_gives_rows(calls)
                ).invariant

        return Relation(
            ctx=self.ctx,
            columns=columns,
            invariant=out & self.ctx.all(self.side),
        )

    def source(self, rtindex: int, env: Env) -> Row:
        """FROM item rtindex, one row, by its kind (rtekind)"""
        rte = (self.query.rtable or ())[rtindex - 1]
        names = tuple(rte.eref.colnames or ())

        match rte.rtekind:
            case RTEKind.RTE_RELATION if rte.relid is not None:
                table = cast(Table | None, self.catalog.relations.get(rte.relid))
                if table:
                    return self.analyzer.table(table, rtindex)
                raise Unsupported(f"relation {rte.relid} outside the fetched catalog")

            case RTEKind.RTE_SUBQUERY if rte.subquery is not None:
                if rte.relkind == "v" and rte.relid is not None:
                    view = cast(View | None, self.catalog.relations.get(rte.relid))
                    if view:
                        return self.analyzer.view(view, rtindex, rte.subquery)
                    raise Unsupported(f"view {rte.relid} outside the fetched catalog")

                return self.child(rte.subquery, env).unstored(rtindex, names)

            case RTEKind.RTE_JOIN | RTEKind.RTE_GROUP:
                exprs = rte.joinaliasvars or rte.groupexprs or ()
                dropped = tuple(n for n, x in enumerate(exprs, 1) if x is None)
                ev = Evaluator(env)
                return Relation.from_cols(
                    self.ctx,
                    tuple(ev.eval(x) for x in exprs if x is not None),
                    self.ctx.true,
                ).unstored(rtindex, names, dropped)

            case RTEKind.RTE_FUNCTION:
                dropped = self.catalog.dropped(rte.functions or ())
                return self.functions(rte, env).unstored(rtindex, names, dropped)

            case RTEKind.RTE_TABLEFUNC if rte.tablefunc is not None:
                return self.table_function(rte.tablefunc, env).unstored(rtindex, names)

            case RTEKind.RTE_CTE:
                if rte.self_reference:
                    raise Unsupported("WITH RECURSIVE's self-reference is not read yet")

                return (
                    env.up(cast(int, rte.ctelevelsup))
                    .analyzer.cte(cast(str, rte.ctename))
                    .unstored(rtindex, names)
                )

            case RTEKind.RTE_VALUES:
                ev = Evaluator(env)
                lists = (
                    Relation(self.ctx, tuple(ev.eval(x) for x in row), self.ctx.true)
                    for row in rte.values_lists or ()
                )
                return reduce(Relation.union, lists).unstored(rtindex, names)

            case _:
                raise Unsupported(f"FROM item of kind {rte.rtekind.name}")

    def functions(self, rte: RangeTblEntry, env: Env) -> Relation:
        ctx, ev = self.ctx, Evaluator(env)
        each: list[Relation] = []
        for f in rte.functions or ():
            e = cast(Expr, f.funcexpr)  # the parser always sets it
            match e:
                case FuncExpr(funcid=fn, args=args):
                    value = ev.feval.call(fn, [ev.eval(a) for a in args or ()], e)
                case _:
                    value = ev.eval(e)
            columns = ev.feval.split(f, value)
            each.append(Relation(ctx, columns, ev.gives_rows(e)))
        rows = t.rows_from(ctx, each)
        if rte.funcordinality:
            return Relation(ctx, (*rows.columns, Opaque(ctx.false)), rows.invariant)
        return rows

    def table_function(self, tf: TableFunc, env: Env) -> Relation:
        """XMLTABLE, JSON_TABLE"""
        ev = Evaluator(env)
        return Relation(self.ctx, ev.table_columns(tf), ev.gives_rows(tf))

    def cte(self, name: str) -> Relation:
        template = self._cte_cache.get(name)
        if template is not None:
            return template.materialize()
        cte = next(c for c in self.query.cteList or () if c.ctename == name)
        relation = self.child(cte.ctequery, self.env(Row.unit(self.ctx)))
        self._cte_cache[name] = Template(relation.compress())
        return relation

    def subquery(self, expr: Query, env: Env) -> Subquery:
        relation = self.child(expr, env)
        sub = Subquery(relation, self.ctx.fresh(Kind.EMPTY))
        self.side.append((~sub.empty).implies(relation.invariant))
        return sub


class Analyzer:
    def __init__(
        self,
        ctx: Context,
        catalog: Catalog,
    ):
        self.ctx = ctx
        self.catalog = catalog
        self._view_cache: dict[Oid, Template] = {}

    def run(self, query: Query):
        return ScopedAnalyzer(self, query, None).analyse()

    def table(self, table: Table, rtindex: int) -> Row:
        return Relation.from_table(self.ctx, table).stored(rtindex, table)

    def view(self, view: View, rtindex: int, query: Query) -> Row:
        template = self._view_cache.get(view.oid)
        if template is not None:
            return template.materialize().stored(rtindex, view)

        relation = self._view_relation(view, query)
        self._view_cache[view.oid] = Template(relation)
        return relation.stored(rtindex, view)

    def _view_relation(self, view: View, query: Query) -> Relation:
        stored_view = self.catalog.views.import_(self.ctx, view.oid)
        if stored_view is not None:
            return Relation.from_stored_view(self.ctx, stored_view)

        # a query the engine can't analyse: its columns maybe NULL
        try:
            relation = self.run(query)
        except Unsupported:
            relation = Relation.from_view(self.ctx, view)

        self.catalog.views.export(self.ctx, view.oid, relation)
        return relation
