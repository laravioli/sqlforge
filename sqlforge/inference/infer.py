from __future__ import annotations

import logging
from functools import cached_property, reduce
from typing import cast, overload

from sqlglot import exp
from sqlglot.errors import SqlglotError
from sqlglot.optimizer import Scope

from . import transfer as t
from .catalog import Catalog, PGKey, Table, View
from .context import Context, Formula, Kind
from .evaluation import Env, Evaluator, Notebook
from .evaluation.syntax import is_join_group, is_plain_aggregate
from .exception import Unsupported
from .prepare import prepare_view
from .structures.col import fresh_col
from .structures.relation import Relation, Row, Subquery, Template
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
        scope = self.scope
        match scope.expression:
            case exp.Select():
                relation = self.select()
            case exp.SetOperation() as node:
                left, right = (
                    self.child(s, self.outer) for s in scope.set_operation_scopes
                )
                relation = t.setop(node, left, right)
            case node:
                raise Unsupported(f"scope {type(node).__name__}")
        return relation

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
        select = self.scope.expression
        from_ = select.args.get("from_")
        if from_ is None:
            return Row.unit(self.ctx)
        return self._join(select, Env(self, Row.unit(self.ctx), self.outer))

    def _join(self, expr: exp.Expr, env: Env) -> Row:
        """
        Rules:

        - JOIN is left-associative and binds tighter than the comma:
          a, b RIGHT JOIN c  =  a × (b ⟖ c)        a is never padded
        - a LATERAL item sees every FROM item on its left; an ON sees only its two operands.
        """
        match expr:
            case exp.Select():
                left = self._join(expr.args.get("from_").this, env)  # type: ignore
            case _ if is_join_group(expr):
                left = self._join(expr.this, env)  # resolve to a subquery
            case exp.Table() | exp.Subquery():
                left = self.source(expr)
            case exp.Lateral():
                left = self.source(expr, env)
            case _:
                raise Unsupported(f"{expr} is not supported in a join")

        joins = expr.args.get("joins")
        if not joins:
            return left

        def step(acc: tuple[Row, Row], join: exp.Join) -> tuple[Row, Row]:
            # closed: the comma trees already finished, left: the one being built
            closed, left = acc
            if t.JoinKind.from_expr(join) is t.JoinKind.COMMA:
                closed = closed.cross(left)
                right = self._join(join.this, env.extend(closed))
                return closed, right

            right = self._join(join.this, env.extend(closed, left))
            on = join.args.get("on")

            if on is not None:
                t_on, _ = Evaluator(env.bind(left.cross(right))).pred(on)
            else:
                t_on = self.ctx.true
            return closed, t.join(self.ctx, join, left, right, t_on)

        closed, tree = reduce(step, joins, (Row.unit(self.ctx), left))
        return closed.cross(tree)

    def _where(self, row: Row):
        where = self.scope.expression.args.get("where")
        if where is None:
            return row
        t_where, _ = Evaluator(Env(self, row, self.outer)).pred(where.this)
        return row.filter(t_where)

    def _group_by(self, row: Row):
        if is_plain_aggregate(self.scope.expression):  # type: ignore
            no_input_row = self.ctx.fresh(Kind.EMPTY)
            return Row(row.items, (~no_input_row).implies(row.invariant))
        return row

    def _having(self, row: Row):
        return row

    def _window(self, row: Row):
        return row

    def _project(self, row: Row) -> Relation:
        select = cast(exp.Select, self.scope.expression)
        ev = Evaluator(Env(self, row, self.outer))
        values = [ev.eval(e) for e in select.selects]  # side-effect : self.side
        invariant = row.invariant & self.ctx.all(self.side)

        return Relation(
            ctx=self.ctx,
            names=tuple(e.alias_or_name for e in select.selects),
            columns=tuple(v.to_col() for v in values),
            invariant=invariant,
        )

    @cached_property
    def _subqueries(self) -> dict[exp.Expr, Scope]:
        return {s.expression: s for s in self.scope.subquery_scopes}

    def subquery(self, expr: exp.Select | exp.SetOperation, env: Env) -> Subquery:
        return Subquery(
            self.child(self._subqueries[expr], env), self.ctx.fresh(Kind.EMPTY)
        )

    @overload
    def source(self, node: exp.Table | exp.Subquery, outer: None = None) -> Row: ...
    @overload
    def source(self, node: exp.Lateral, outer: Env) -> Row: ...
    def source(
        self, node: exp.Table | exp.Subquery | exp.Lateral, outer: Env | None = None
    ) -> Row:
        alias = node.alias_or_name
        if alias not in self.scope.selected_sources:
            raise Unsupported(f"source {type(node).__name__} {alias!r}")

        _, src = self.scope.selected_sources[alias]

        match node:
            case exp.Table() if isinstance(node.this, exp.Identifier):
                if isinstance(src, Scope):
                    return self.analyzer.cte(src, alias)
                else:
                    return self.analyzer.scan(src, alias)

            case exp.Subquery():
                return self.child(src, self.outer).row(alias)  # type: ignore

            case exp.Lateral() if isinstance(node.this, exp.Subquery):  # not LATERAL fn
                return self.child(src.subquery_scopes[0], outer).row(alias)  # type: ignore

            case _:
                raise Unsupported(f"source {type(node).__name__}")


class Analyzer:
    def __init__(
        self,
        ctx: Context,
        catalog: Catalog,
    ):
        self.ctx = ctx
        self.catalog = catalog
        self._cte_cache: dict[Scope, Template] = {}
        self._view_cache: dict[tuple[str | None, str], Template] = {}

    def run(self, scope: Scope):
        return ScopedAnalyzer(self, scope, None).analyse()

    def scan(self, tab: exp.Table, alias: str) -> Row:

        key = PGKey((tab.db or None, tab.name))
        source = self.catalog.source(key)

        match source:
            # tables and views are the only sources of stored oid
            case Table() as table:
                type = cast(Composite, self.catalog.abstract_type(table.oid))
                return self._table_relation(table).row(alias, True, type)

            case View() as view:
                template = self._view_cache.get(key)
                type = cast(Composite, self.catalog.abstract_type(view.oid))
                if template is not None:
                    return template.materialize().row(alias, True, type)

                relation = self._view_relation(view)
                self._view_cache[key] = Template(relation)
                return relation.row(alias, True, type)

            case None:
                raise Unsupported(f"Unknown source {key}")

    def _table_relation(self, source: Table) -> Relation:

        return Relation(
            ctx=self.ctx,
            names=tuple(source.columns.keys()),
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
                    names=tuple(view.columns),
                    columns=stored_view.columns,
                    invariant=stored_view.invariant,
                )
            ).materialize()

        try:
            relation = self.run(prepare_view(view, self.catalog.mapping_schema))
        except Exception as e:
            if not isinstance(e, (SqlglotError, Unsupported)):
                logger.warning(
                    "inference failed on view %s.%s", *(view.ns, view.name), exc_info=e
                )

            relation = Relation(
                ctx=self.ctx,
                names=tuple(view.columns),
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

    def cte(self, cte_scope: Scope, alias: str) -> Row:
        template = self._cte_cache.get(cte_scope)

        if template is None:
            relation = self.run(cte_scope)
            template = self._cte_cache[cte_scope] = Template(
                relation if cte_scope.is_correlated_subquery else relation.compress()
            )
            return relation.row(alias)

        return template.materialize().row(alias)
