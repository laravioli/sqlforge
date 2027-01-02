from __future__ import annotations

import logging

from sqlforge.introspection.structures import Oid
from sqlforge.tree.nodes import Query

from .catalog import Catalog, View
from .context import Context, Formula
from .exception import Unsupported
from .executor import Env, Notebook, Root, SubPlan
from .planner import Planner
from .structures.relation import Relation, Row, Template

logger = logging.getLogger(__name__)


class Scope:
    def __init__(self, analyzer: Analyzer, root: Root, outer: Env | None):
        self.analyzer = analyzer
        self.root = root
        self.outer = outer
        self.ctx = analyzer.ctx
        self.side: list[Formula] = []
        self.catalog = self.analyzer.catalog
        self.notebook: Notebook = Notebook(self.ctx, self.catalog, analyzer.subplans)
        self._cte_cache: dict[str, Template] = {}

    def env(self, row: Row) -> Env:
        return Env(self, self.ctx, self.catalog, self.notebook, row, self.outer)

    def run(self):
        return self.root(self.env(Row.unit(self.ctx)))

    def child(self, root: Root, outer: Env | None):
        """
        Analyse a child query
                Params:
                    root: plan node to analyse, parent is paused and wait for the analysis
                    outer: the env you want the child to look for external column
        """
        return type(self)(self.analyzer, root, outer).run()

    def view(self, view: View, rtindex: int, root: Root) -> Row:
        template = self.analyzer.view_cache.get(view.oid)
        if template is not None:
            return template.materialize().stored(rtindex, view)

        relation = self.analyzer.view_relation(view, root)
        self.analyzer.view_cache[view.oid] = Template(relation)
        return relation.stored(rtindex, view)

    def cte(self, name: str, root: Root) -> Relation:
        template = self._cte_cache.get(name)
        if template is not None:
            return template.materialize()
        relation = self.child(root, self.env(Row.unit(self.ctx)))
        self._cte_cache[name] = Template(relation.compress())
        return relation


class Analyzer:
    def __init__(
        self,
        stmt: Query,
        ctx: Context,
        catalog: Catalog,
    ):
        self.stmt = stmt
        self.ctx = ctx
        self.catalog = catalog
        self.subplans: dict[int, SubPlan] = {}
        self.view_cache: dict[Oid, Template] = {}

    def run(self):
        plan = Planner.stmt(self.stmt, self.catalog)
        self.subplans = plan.subplans
        return Scope(self, plan.root, None).run()

    def view_relation(self, view: View, root: Root) -> Relation:
        stored_view = self.catalog.views.import_(self.ctx, view.oid)
        if stored_view is not None:
            return Relation.from_stored_view(self.ctx, stored_view)

        # a query the engine can't analyse: its columns maybe NULL
        try:
            relation = Scope(self, root, None).run()
        except Unsupported:
            relation = Relation.from_view(self.ctx, view)

        self.catalog.views.export(self.ctx, view.oid, relation)
        return relation
