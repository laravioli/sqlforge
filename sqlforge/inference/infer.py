from __future__ import annotations

import logging
from typing import cast

from pglast import ast

from sqlforge.introspection.structures import Oid

from . import transfer as t
from .catalog import Catalog, Table, View
from .context import Context, Formula, Kind
from .evaluation import Env, Evaluator, Notebook
from .exception import Unsupported
from .structures.col import CCol
from .structures.relation import Relation, Row, Subquery, Template
from .structures.types import Composite

logger = logging.getLogger(__name__)


class ScopedAnalyzer:
    def __init__(self, analyzer: Analyzer, stmt: ast.SelectStmt, outer: Env | None):
        self.analyzer = analyzer
        self.stmt = stmt
        self.outer = outer
        self.ctx = analyzer.ctx
        self.side: list[Formula] = []
        self.notebook: Notebook = Notebook(self.ctx)
        self.catalog = self.analyzer.catalog

    def analyse(self):
        # rewritten tree: a set operation's two sides
        # (query.setOperations, each side an rtable subquery) or one SELECT
        match self.stmt:
            # rewritten tree: query.setOperations, each side a subquery of query.rtable
            case ast.SelectStmt(larg=ast.SelectStmt() as l, rarg=ast.SelectStmt() as r):
                left, right = self.child(l, self.outer), self.child(r, self.outer)
                return t.setop(self.stmt, left, right)
            case _:
                return self.select()

    def child(self, stmt: ast.SelectStmt, outer: Env | None):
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
        env = Env(self, Row.unit(self.ctx), self.outer)
        row = Row.unit(self.ctx)
        for item in self.stmt.fromClause or ():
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

                # rewritten tree: a join with USING or NATURAL, or under an alias, is an
                # item of its own (JoinExpr.rtindex): its merged columns
                if expr.rtindex:
                    return row.cross(self.source(expr.rtindex, env.bind(row)))
                return row

            case ast.RangeTblRef(rtindex=int() as n):
                return self.source(n, env)

            # rewritten tree: every FROM item is a RangeTblRef to its query.rtable entry
            # (a TABLESAMPLE is the entry's tablesample)
            case _:
                raise Unsupported(f"FROM {type(expr).__name__}: no rewritten tree yet")

    def _where(self, row: Row):
        where = self.stmt.whereClause
        if where is None:
            return row
        t_where, _ = Evaluator(Env(self, row, self.outer)).pred(where)
        return row.filter(t_where)

    def _group_by(self, row: Row):
        # rewritten tree: query.groupClause, groupingSets, hasAggs and havingQual say
        # whether the rows are grouped, and whether the query is a plain aggregate (one row
        # even without an input row). Until then: no GROUP BY, and any query may be one
        # stays with the rewritten tree: grouping, and a plain aggregate's row without
        # input (query.groupClause, hasAggs; on 18 the grouped columns are an RTE_GROUP
        # item)
        if self.stmt.groupClause:
            raise Unsupported("GROUP BY: no rewritten tree yet")
        no_input_row = self.ctx.fresh(Kind.EMPTY)
        return Row(row.items, (~no_input_row).implies(row.invariant))

    def _project(self, row: Row) -> Relation:
        # rewritten tree: the select list's values (query.targetList,
        # without resjunk)
        ev = Evaluator(Env(self, row, self.outer))
        # rewritten tree: query.targetList, without its resjunk entries
        columns = tuple(
            ev.eval(target.val).to_col() for target in self.stmt.targetList or ()
        )
        invariant = row.invariant & self.ctx.all(self.side)

        return Relation(
            ctx=self.ctx,
            columns=columns,
            invariant=invariant,
        )

    def subquery(self, expr: ast.SelectStmt, env: Env) -> Subquery:
        # rewritten tree: a SubLink's query analysed one level down; it
        # may be empty
        return Subquery(self.child(expr, env), self.ctx.fresh(Kind.EMPTY))

    def source(self, rtindex: int, env: Env) -> Row:
        """FROM item rtindex, read where env stands"""
        # rewritten tree: FROM item rtindex read by its rtable entry: a
        # relation, a subquery, a WITH query, a join's columns, VALUES, the grouping
        # rewritten tree: query.rtable[rtindex - 1] is the item; by its rtekind:
        # - RTE_RELATION, a table or view (relid): self.analyzer.scan of the catalog's
        #   relation; a view's query comes inline, analysed once (Analyzer._view_relation)
        # - RTE_SUBQUERY: self.child(rte.subquery, env if rte.lateral else self.outer)
        #   .row(rtindex, rte.eref.colnames)
        # - RTE_CTE, a WITH query (ctename, ctelevelsup): analysed once, its relation kept
        #   (Template, compressed) and a fresh copy at each reading
        # - RTE_JOIN, a join's columns (joinaliasvars): each evaluated on the joined row
        raise Unsupported(f"FROM item {rtindex}: no rewritten tree yet")


class Analyzer:
    def __init__(
        self,
        ctx: Context,
        catalog: Catalog,
    ):
        self.ctx = ctx
        self.catalog = catalog
        self._view_cache: dict[Oid, Template] = {}

    def run(self, stmt: ast.SelectStmt):
        return ScopedAnalyzer(self, stmt, None).analyse()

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

        # rewritten tree: the view's query comes inline, as the FROM item's subquery
        # (rte.relid names the view): analyse it here, once per run. Until then, and when
        # it can't be analysed, each of its columns may be NULL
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
