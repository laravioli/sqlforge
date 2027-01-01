from __future__ import annotations

import logging
from typing import cast

from sqlforge.inference.executor import (
    Agg,
    CteScan,
    Filter,
    From,
    FunctionScan,
    GroupAgg,
    Join,
    Node,
    PlainAgg,
    Result,
    Root,
    Scan,
    SeqScan,
    SetOp,
    SubqueryScan,
    TableFuncScan,
    ValuesScan,
    ViewScan,
    Window,
)
from sqlforge.introspection.structures import Oid
from sqlforge.tree.enums import CmdType, FrameOption, GroupingSetKind, RTEKind
from sqlforge.tree.nodes import (
    Aggref,
    JoinExpr,
    Query,
    RangeTblRef,
    SetOperationStmt,
    WindowFunc,
    walk,
)

from .catalog import Catalog, Table, View
from .context import Context, Formula, Kind
from .exception import Unsupported
from .executor import Env, Notebook
from .structures.relation import Relation, Row, Subquery, Template

logger = logging.getLogger(__name__)


class Scope:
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
        return Env(self, self.ctx, self.catalog, self.notebook, row, self.outer)

    def analyse(self) -> Relation:
        if self.query.commandType != CmdType.CMD_SELECT:
            raise Unsupported("DML is not read yet")
        return self.execute(self.plan())

    def execute(self, node: Root):
        return node(self.env(Row.unit(self.ctx)))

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

    def plan(self) -> SetOp | Result:
        if setop := self.query.setOperations:
            names = tuple(e.resname or "" for e in self.query.targetList or ())
            return SetOp(
                names,
                setop.op,
                self.arm(setop.larg, names),
                self.arm(setop.rarg, names),
                setop.lcasts or (),
                setop.rcasts or (),
            )

        node = From(
            tuple(
                self.join(item)
                if isinstance(item, JoinExpr)
                else self.scan(item.rtindex)
                for item in self.query.jointree.fromlist or ()
            )
        )
        if where := self.query.jointree.quals:
            node = Filter(node, where)
        if groupby := self.group_by(node):
            node = groupby
            if having := self.query.havingQual:
                node = Filter(node, having)

        targets = self.query.targetList or ()
        if self.query.hasWindowFuncs:
            node = Window(
                node,
                tuple(
                    w
                    for t in targets
                    for w in walk(t.expr, prune=Query)
                    if isinstance(w, WindowFunc)
                ),
                tuple(
                    FrameOption(c.frameOptions) for c in self.query.windowClause or ()
                ),
            )
        return Result(
            node,
            tuple(t for t in targets if not t.resjunk),
            self.query.set_returning(t.expr for t in targets),
        )

    def arm(
        self, arm: SetOperationStmt | RangeTblRef, names: tuple[str, ...]
    ) -> SetOp | SubqueryScan:
        match arm:
            case SetOperationStmt(larg=l, rarg=r, lcasts=lc, rcasts=rc):
                return SetOp(
                    names,
                    arm.op,
                    self.arm(l, names),
                    self.arm(r, names),
                    lc or (),
                    rc or (),
                )
            case RangeTblRef(rtindex=n):
                return cast(SubqueryScan, self.scan(n))

    def join(self, join: JoinExpr):
        rte = (self.query.rtable or ())[join.rtindex - 1]
        left = join.larg
        right = join.rarg

        return Join(
            join.rtindex,
            tuple(rte.eref.colnames or ()),
            rte.joinaliasvars or (),
            join.jointype,
            self.join(left) if isinstance(left, JoinExpr) else self.scan(left.rtindex),
            self.join(right)
            if isinstance(right, JoinExpr)
            else self.scan(right.rtindex),
            join.quals,
        )

    def group_by(self, node: Node) -> Agg | None:
        q = self.query
        # a query is grouped when it has aggregates, GROUP BY, HAVING or grouping sets
        # (parseCheckAggregates); any other query gets no Agg
        if not (
            q.hasAggs or q.groupClause or q.havingQual is not None or q.groupingSets
        ):
            return None
        if any(
            g.kind != GroupingSetKind.GROUPING_SET_EMPTY for g in q.groupingSets or ()
        ):
            raise Unsupported("grouping sets are not read yet")

        aggs = tuple(
            a
            for root in (*(t.expr for t in q.targetList or ()), q.havingQual)
            if root is not None
            for a in walk(root, prune=Query)
            if isinstance(a, Aggref) and a.agglevelsup == 0
        )
        if q.groupClause:
            for n, rte in enumerate(q.rtable or (), start=1):
                if rte.rtekind == RTEKind.RTE_GROUP:
                    srfs = q.set_returning(rte.groupexprs or ())
                    return GroupAgg(
                        node,
                        aggs,
                        n,
                        tuple(rte.eref.colnames or ()),
                        rte.groupexprs or (),
                        srfs,
                    )
        return PlainAgg(node, aggs)

    def scan(self, rtindex: int) -> Scan:
        rte = (self.query.rtable or ())[rtindex - 1]
        names = tuple(rte.eref.colnames or ())

        match rte.rtekind:
            case RTEKind.RTE_RELATION if rte.relid is not None:
                table = cast(Table | None, self.catalog.relations.get(rte.relid))
                if not table:
                    raise Unsupported(
                        f"relation {rte.relid} outside the fetched catalog"
                    )
                return SeqScan(rtindex, table)

            case RTEKind.RTE_SUBQUERY if rte.subquery is not None:
                if rte.relkind == "v" and rte.relid is not None:
                    view = cast(View | None, self.catalog.relations.get(rte.relid))
                    if not view:
                        raise Unsupported(
                            f"view {rte.relid} outside the fetched catalog"
                        )
                    return ViewScan(rtindex, view, rte.subquery)

                return SubqueryScan(rtindex, names, rte.subquery)

            case RTEKind.RTE_FUNCTION:
                return FunctionScan(
                    rtindex,
                    names,
                    rte.functions or (),
                    bool(rte.funcordinality),
                    self.catalog.dropped(rte.functions or ()),
                )

            case RTEKind.RTE_TABLEFUNC if rte.tablefunc is not None:
                return TableFuncScan(rtindex, names, rte.tablefunc)

            case RTEKind.RTE_CTE:
                if rte.self_reference:
                    raise Unsupported("WITH RECURSIVE's self-reference is not read yet")

                return CteScan(
                    rtindex, names, cast(int, rte.ctelevelsup), cast(str, rte.ctename)
                )

            case RTEKind.RTE_VALUES:
                return ValuesScan(rtindex, names, rte.values_lists or ())

            case _:
                raise Unsupported(f"FROM item of kind {rte.rtekind.name}")

    def view(self, view: View, rtindex: int, query: Query) -> Row:
        return self.analyzer.view(view, rtindex, query)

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
        return Scope(self, query, None).analyse()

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
