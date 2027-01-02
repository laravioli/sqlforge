from __future__ import annotations

from collections.abc import Iterator
from typing import cast

from msgspec import Struct

from sqlforge.tree.enums import CmdType, FrameOption, GroupingSetKind, RTEKind
from sqlforge.tree.nodes import (
    Aggref,
    GroupingFunc,
    JoinExpr,
    Query,
    RangeTblRef,
    SetOperationStmt,
    SubLink,
    WindowFunc,
    walk,
)

from .catalog import Catalog, Table, View
from .exception import Unsupported
from .executor import (
    CteScan,
    FallBack,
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
    SubPlan,
    SubqueryScan,
    TableFuncScan,
    ValuesScan,
    ViewScan,
    WindowAgg,
)


class Plan(Struct, frozen=True):
    root: Root
    subplans: dict[int, SubPlan]


class Planner:
    def __init__(
        self,
        parent: Planner | None,
        query: Query,
        catalog: Catalog,
        subplans: dict[int, SubPlan],
    ):
        self.parent = parent
        self.query = query
        self.catalog = catalog
        self._ctes: dict[str, Root] = {}
        self._subplans = subplans

    @classmethod
    def stmt(cls, query: Query, catalog: Catalog) -> Plan:
        subplans: dict[int, SubPlan] = {}
        root = cls(None, query, catalog, subplans).plan()
        return Plan(root, subplans)

    @property
    def sublinks(self) -> Iterator[SubLink]:
        if not self.query.hasSubLinks:
            return

        yield from _sublinks(self.query)

    def child(self, query: Query) -> Root:
        try:
            return Planner(self, query, self.catalog, self._subplans).plan()
        except Unsupported:
            targets = (
                query.targetList
                if query.commandType == CmdType.CMD_SELECT
                else query.returningList
            )
            return FallBack(
                tuple(
                    self.catalog.shape_of(t.expr)
                    for t in targets or ()
                    if not t.resjunk
                )
            )

    def plan(self) -> Root:
        if self.query.commandType != CmdType.CMD_SELECT:
            raise Unsupported("DML is not read yet")

        for cte in self.query.cteList or ():
            if cte.cterefcount:
                self._ctes[cast(str, cte.ctename)] = self.child(cte.ctequery)

        for s in self.sublinks:
            self._subplans[id(s)] = SubPlan(self.child(s.subselect))

        if setop := self.query.setOperations:
            return self.setop(setop)
        node = self.from_()
        node = self.where(node)
        node = self.group_by(node)
        node = self.having(node)

        node = self.window(node)
        return self.project(node)

    def setop(self, setop: SetOperationStmt):
        names = tuple(e.resname or "" for e in self.query.targetList or ())
        return SetOp(
            names,
            setop.op,
            self.arm(setop.larg, names),
            self.arm(setop.rarg, names),
            setop.lcasts or (),
            setop.rcasts or (),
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
                    return ViewScan(rtindex, view, self.child(rte.subquery))

                return SubqueryScan(rtindex, names, self.child(rte.subquery))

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
                levelsup, name = cast(int, rte.ctelevelsup), cast(str, rte.ctename)
                owner = self
                for _ in range(levelsup):
                    owner = cast(Planner, owner.parent)
                root = owner._ctes[name]
                return CteScan(rtindex, names, levelsup, name, root)

            case RTEKind.RTE_VALUES:
                return ValuesScan(rtindex, names, rte.values_lists or ())

            case _:
                raise Unsupported(f"FROM item of kind {rte.rtekind.name}")

    def from_(self):
        return From(
            tuple(
                self.join(item)
                if isinstance(item, JoinExpr)
                else self.scan(item.rtindex)
                for item in self.query.jointree.fromlist or ()
            )
        )

    def where(self, node: Node):
        if where := self.query.jointree.quals:
            return Filter(node, where)
        return node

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

    def group_by(self, node: Node):
        q = self.query
        # a query is grouped when it has aggregates, GROUP BY, HAVING or grouping sets
        # (parseCheckAggregates); any other query gets no Agg
        if not (
            q.hasAggs or q.groupClause or q.havingQual is not None or q.groupingSets
        ):
            return node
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

    def having(self, node: Node):
        if having := self.query.havingQual:
            node = Filter(node, having)
        return node

    def window(self, node: Node):
        targets = self.query.targetList or ()
        if self.query.hasWindowFuncs:
            return WindowAgg(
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
        return node

    def project(self, node: Node):
        targets = self.query.targetList or ()
        return Result(
            node,
            tuple(t for t in targets if not t.resjunk),
            self.query.set_returning(t.expr for t in targets),
        )


def _sublinks(node: Query | Aggref | GroupingFunc) -> Iterator[SubLink]:
    for n in walk(node, prune=(Query, Aggref, GroupingFunc), skip_root=True):
        match n:
            case SubLink():
                yield n
            case Aggref(agglevelsup=0) | GroupingFunc(agglevelsup=0):
                yield from _sublinks(n)
            case _:
                # a subquery, its own Planner's; an outer aggregate, its own level's
                pass
