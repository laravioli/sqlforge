from __future__ import annotations

import logging
from functools import cached_property
from typing import cast

from pglast import ast
from pglast.enums import SetOperation
from pglast.parser import ParseError

from sqlforge.introspection.structures import Oid

from . import transfer as t
from .catalog import Catalog, Table, View
from .context import Context, Formula, Kind
from .evaluation import Env, Evaluator, Notebook
from .evaluation.syntax import is_plain_aggregate
from .exception import Unsupported
from .prepare import prepare_view
from .structures.col import CCol, fresh_col
from .structures.relation import Relation, Row, Subquery, Template
from .structures.scope import Cte, DerivedTable, Scope, UsingJoin
from .structures.types import Composite

logger = logging.getLogger(__name__)


class ScopedAnalyzer:
    def __init__(self, analyzer: Analyzer, scope: Scope, outer: Env | None):
        self.analyzer = analyzer
        self.scope = scope
        self.outer = outer
        self.ctx = analyzer.ctx
        self.side: list[Formula] = []
        self.notebook: Notebook = Notebook(self.ctx)
        self.catalog = self.analyzer.catalog

    def analyse(self):
        node = self.scope.stmt
        if node.op is SetOperation.SETOP_NONE:
            return self.select()

        left, right = (
            self.child(s, self.outer) for s in self.scope.set_operation_scopes
        )
        return t.setop(node, left, right)

    def child(self, scope: Scope, outer: Env | None):
        """
        Analyse a child scope
                Params:
                    scope: child to analyse, parent is paused and wait for the analysis
                    outer: the env you want the child to look for external column
        """
        return type(self)(self.analyzer, scope, outer).analyse()

    def select(self) -> Relation:
        row = self._from()
        row = self._where(row)
        row = self._group_by(row)
        row = self._having(row)
        row = self._window(row)

        return self._project(row)

    def _from(self):
        env = Env(self, Row.unit(self.ctx), self.outer)
        row = Row.unit(self.ctx)
        for item in self.scope.stmt.fromClause or ():
            row = row.cross(self._join(item, env.extend(row)))
        return row

    def _join(self, expr: ast.Node, env: Env) -> Row:
        """
        Rules:

        - JOIN is left-associative and binds tighter than the comma: PostgreSQL's tree
          says it, a, b RIGHT JOIN c is (a, (b RIGHT JOIN c)) and a is never padded
        - a LATERAL item sees every FROM item on its left; an ON sees only its two operands.
        """
        match expr:
            case ast.JoinExpr(larg=ast.Node() as l, rarg=ast.Node() as r, quals=on):
                left = self._join(l, env)
                right = self._join(r, env.extend(left))
                if on is not None:
                    t_on, _ = Evaluator(env.bind(left.cross(right))).pred(on)
                else:
                    t_on = self.ctx.true
                row = t.join(self.ctx, expr, left, right, t_on)

                if expr.rtindex:  # using or natural
                    return row.cross(self.source(expr.rtindex, env.bind(row)))
                return row

            case (
                ast.RangeTblRef(rtindex=int() as n)
                | ast.RangeTableSample(relation=ast.RangeTblRef(rtindex=int() as n))
            ):
                return self.source(n, env)

            case _:  # the resolver refused the others
                raise AssertionError(f"FROM {type(expr).__name__}")

    def _where(self, row: Row):
        where = self.scope.stmt.whereClause
        if where is None:
            return row
        t_where, _ = Evaluator(Env(self, row, self.outer)).pred(where)
        return row.filter(t_where)

    def _group_by(self, row: Row):
        if is_plain_aggregate(self.scope.stmt):
            no_input_row = self.ctx.fresh(Kind.EMPTY)
            return Row(row.items, (~no_input_row).implies(row.invariant))
        return row

    def _having(self, row: Row):
        return row

    def _window(self, row: Row):
        return row

    def _project(self, row: Row) -> Relation:
        ev = Evaluator(Env(self, row, self.outer))
        columns = tuple(ev.eval(o).to_col() for o in self.scope.outputs)
        invariant = row.invariant & self.ctx.all(self.side)

        return Relation(
            ctx=self.ctx,
            columns=columns,
            invariant=invariant,
        )

    @cached_property
    def _subqueries(self) -> dict[int, Scope]:

        return {id(s.stmt): s for s in self.scope.subquery_scopes}

    def subquery(self, expr: ast.SelectStmt, env: Env) -> Subquery:
        return Subquery(
            self.child(self._subqueries[id(expr)], env), self.ctx.fresh(Kind.EMPTY)
        )

    def source(self, rtindex: int, env: Env) -> Row:
        """
        the row of FROM item rtindex (1 for the first); env: what a LATERAL item sees (the
        items on its left), or a join's joined row
        """
        item = self.scope.from_items[rtindex - 1]
        match item.source:
            case Table() | View() as source:
                return self.analyzer.scan(source, rtindex)

            case Cte(scope=cte):
                return self.analyzer.cte(cte, rtindex, item.colnames)

            case DerivedTable(scope=sub, lateral=lateral):
                relation = self.child(sub, env if lateral else self.outer)
                return relation.row(rtindex, item.colnames)

            # a USING join's merged columns, each what it reads on the joined row
            case UsingJoin(aliases=aliases):
                ev = Evaluator(env)
                columns = tuple(ev.eval(a).to_col() for a in aliases)
                relation = Relation(self.ctx, columns, self.ctx.true)
                return relation.row(rtindex, item.colnames)


class Analyzer:
    def __init__(
        self,
        ctx: Context,
        catalog: Catalog,
    ):
        self.ctx = ctx
        self.catalog = catalog
        self._cte_cache: dict[Scope, Template] = {}
        self._view_cache: dict[Oid, Template] = {}

    def run(self, scope: Scope):
        return ScopedAnalyzer(self, scope, None).analyse()

    def scan(self, source: Table | View, rtindex: int) -> Row:
        """FROM item rtindex, a table or view"""
        type = cast(Composite, self.catalog.abstract_type(source.oid))
        match source:
            case Table() as table:
                relation = self._table_relation(table)

            case View() as view:
                template = self._view_cache.get(view.oid)
                if template is not None:
                    relation = template.materialize()
                else:
                    relation = self._view_relation(view)
                    self._view_cache[view.oid] = Template(relation)

        return Row(
            {rtindex: CCol(self.ctx.false, type, True, relation.columns)},
            relation.invariant,
        )

    def _table_relation(self, source: Table) -> Relation:

        return Relation(
            ctx=self.ctx,
            columns=tuple(
                fresh_col(
                    self.ctx.fresh(Kind.BASE)
                    if source.maybe_null(col.name)
                    else self.ctx.false,
                    self.catalog.abstract_type(col.attr_type),
                    self.ctx,
                )
                for col in source.columns.values()
            ),
            invariant=self.ctx.true,
        )

    def _view_relation(self, view: View) -> Relation:
        key = view.oid
        stored_view = self.catalog.views.import_(self.ctx, key)

        if stored_view is not None:
            return Template(
                Relation(
                    ctx=self.ctx,
                    columns=stored_view.columns,
                    invariant=stored_view.invariant,
                )
            ).materialize()

        try:
            relation = self.run(prepare_view(view, self.catalog))
        except Exception as e:
            if not isinstance(e, (ParseError, Unsupported)):
                logger.warning(
                    "inference failed on view %s.%s", *(view.ns, view.name), exc_info=e
                )

            relation = Relation(
                ctx=self.ctx,
                columns=tuple(
                    fresh_col(
                        self.ctx.fresh(Kind.MAYBE),
                        self.catalog.abstract_type(col.attr_type),
                        self.ctx,
                    )
                    for col in view.columns.values()
                ),
                invariant=self.ctx.true,
            )

        self.catalog.views.export(self.ctx, key, relation)
        return relation

    def cte(self, cte_scope: Scope, rtindex: int, names: tuple[str, ...]) -> Row:
        """
        FROM item rtindex, a WITH query; names: the reading's column names (WITH c(x),
        FROM c AS d(y) rename), its whole row's field names
        """
        template = self._cte_cache.get(cte_scope)

        if template is None:
            relation = self.run(cte_scope)
            template = self._cte_cache[cte_scope] = Template(
                relation if cte_scope.is_correlated_subquery else relation.compress()
            )
            return relation.row(rtindex, names)

        return template.materialize().row(rtindex, names)
