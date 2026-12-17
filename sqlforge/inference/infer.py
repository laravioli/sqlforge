from __future__ import annotations

import logging
from functools import reduce
from typing import cast

from sqlforge.introspection.structures import Oid
from sqlforge.tree.enums import RTEKind
from sqlforge.tree.nodes import (
    JoinExpr,
    Query,
    RangeTblRef,
    SetOperationStmt,
)

from . import transfer as t
from .catalog import Catalog, Table, View
from .context import Context, Formula, Kind
from .evaluation import Env, Evaluator, Notebook
from .exception import Unsupported
from .structures.col import CCol, SCol
from .structures.relation import Relation, Row, Subquery, Template
from .structures.types import Composite

logger = logging.getLogger(__name__)


class ScopedAnalyzer:
    def __init__(self, analyzer: Analyzer, query: Query, outer: Env | None):
        self.analyzer = analyzer
        self.query = query
        self.outer = outer
        self.ctx = analyzer.ctx
        self.side: list[Formula] = []
        self.notebook: Notebook = Notebook(self.ctx)
        self.catalog = self.analyzer.catalog
        self.ctes: dict[str, Template] = {}

    def env(self, row: Row) -> Env:
        return Env(self, row, self.outer)

    def analyse(self) -> Relation:
        match self.query.setOperations:
            case SetOperationStmt() as op:
                return self.setop(op)
            case _:
                return self.select()

    def setop(self, arm: SetOperationStmt | RangeTblRef) -> Relation:
        match arm:
            case SetOperationStmt(larg=l, rarg=r):
                return t.setop(arm, self.setop(l), self.setop(r))
            case RangeTblRef(rtindex=n):
                side = cast(Query, (self.query.rtable or ())[n - 1].subquery)
                return self.child(side, self.env(Row.unit(self.ctx)))

    def child(self, stmt: Query, outer: Env | None):
        """
        Analyse a child query
                Params:
                    stmt: child to analyse, parent is paused and wait for the analysis
                    outer: the env you want the child to look for external column
        """
        return type(self)(self.analyzer, stmt, outer).analyse()

    def select(self) -> Relation:
        row = self._from()
        row = self._where(row)
        row = self._group_by(row)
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
                    t_on, _ = Evaluator(env.bind(left.cross(right))).pred(on)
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
        t_where, _ = Evaluator(self.env(row)).pred(where)
        return row.filter(t_where)

    def _group_by(self, row: Row):
        q = self.query
        # GROUP BY: a row is a group, its columns read on an input row
        if q.groupClause:
            env = self.env(row)
            for n, rte in enumerate(q.rtable or (), start=1):
                if rte.rtekind == RTEKind.RTE_GROUP:
                    row = row.cross(self.source(n, env))
            return row
        # no grouping: a row is an input row
        if not (q.hasAggs or q.havingQual is not None or q.groupingSets):
            return row
        # plain aggregate: one row, even without an input row
        no_input_row = self.ctx.fresh(Kind.EMPTY)
        return Row(row.items, (~no_input_row).implies(row.invariant))

    def _project(self, row: Row) -> Relation:
        ev = Evaluator(self.env(row))
        columns = tuple(
            ev.eval(target.expr).to_col()
            for target in self.query.targetList or ()
            if not target.resjunk
        )
        invariant = row.invariant & self.ctx.all(self.side)

        return Relation(
            ctx=self.ctx,
            columns=columns,
            invariant=invariant,
        )

    def subquery(self, expr: Query, env: Env) -> Subquery:
        return Subquery(self.child(expr, env), self.ctx.fresh(Kind.EMPTY))

    def source(self, rtindex: int, env: Env) -> Row:
        rte = (self.query.rtable or ())[rtindex - 1]
        names = tuple(rte.eref.colnames or ())
        relation = None if rte.relid is None else self.catalog.relations.get(rte.relid)

        match rte.rtekind:
            # a table, or a materialized view
            case RTEKind.RTE_RELATION:
                if relation is not None:
                    return self.analyzer.scan(relation, rtindex, None)
                raise Unsupported(f"relation {rte.relid} outside the fetched catalog")

            case RTEKind.RTE_SUBQUERY:
                query = cast(Query, rte.subquery)
                # a view the rewriter expanded
                if relation is not None:
                    return self.analyzer.scan(relation, rtindex, query)

                # subquery
                return self.child(query, env).row(rtindex, names)

            case RTEKind.RTE_JOIN | RTEKind.RTE_GROUP:
                columns = tuple(
                    SCol(self.ctx.true, "unknown")
                    if x is None
                    else Evaluator(env).eval(x).to_col()
                    for x in rte.joinaliasvars or rte.groupexprs or ()
                )
                return Relation(self.ctx, columns, self.ctx.true).row(rtindex, names)

            case RTEKind.RTE_CTE:
                scope = env.up(cast(int, rte.ctelevelsup)).analyzer
                return scope.cte(cast(str, rte.ctename)).row(rtindex, names)

            case RTEKind.RTE_VALUES:
                ev = Evaluator(env)
                relations = (
                    Relation(
                        self.ctx,
                        tuple(ev.eval(x).to_col() for x in row),
                        self.ctx.true,
                    )
                    for row in rte.values_lists or ()
                )
                return reduce(Relation.union, relations).row(rtindex, names)

            case _:  # and a function in FROM, a table function
                raise Unsupported(f"FROM item of kind {rte.rtekind.name}")

    def cte(self, name: str) -> Relation:
        template = self.ctes.get(name)
        if template is not None:
            return template.materialize()
        cte = next(c for c in self.query.cteList or () if c.ctename == name)
        relation = self.child(cte.ctequery, self.env(Row.unit(self.ctx)))
        self.ctes[name] = Template(relation.compress())
        return relation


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

    def scan(self, source: Table | View, rtindex: int, query: Query | None) -> Row:
        """FROM item rtindex, a table or a view"""
        type = cast(Composite, self.catalog.abstract_type(source.oid))
        match source:
            case Table() as table:
                relation = self._table_relation(table)

            case View() as view:
                template = self._view_cache.get(view.oid)
                if template is not None:
                    relation = template.materialize()
                else:
                    relation = self._view_relation(view, query)
                    self._view_cache[view.oid] = Template(relation)

        return Row(
            {rtindex: CCol(self.ctx.false, type, True, relation.columns)},
            relation.invariant,
        )

    def _table_relation(self, source: Table) -> Relation:

        return Relation(
            ctx=self.ctx,
            columns=tuple(
                CCol.fresh(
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

    def _view_relation(self, view: View, query: Query | None) -> Relation:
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
            if query is None:
                raise Unsupported("a materialized view's query isn't in the tree")
            relation = self.run(query)
        except Unsupported:
            relation = Relation(
                ctx=self.ctx,
                columns=tuple(
                    CCol.fresh(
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
