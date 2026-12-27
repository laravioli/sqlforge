from __future__ import annotations

from collections.abc import Callable, Generator
from dataclasses import dataclass
from typing import cast

from sqlforge.introspection.builtins import AggNull, Builtins, NullWhen, WindowNull
from sqlforge.introspection.structures import (
    Aggregate,
    ArrayType,
    BaseType,
    BtreeCmpOp,
    CompositeKind,
    CompositeType,
    DomainType,
    Function,
    Oid,
    PGData,
    PGType,
    PGTypeRegister,
    SubscriptableType,
    ViewType,
    Volatility,
)
from sqlforge.tree.nodefuncs import BOOL_OID, RECORD_OID, expr_type
from sqlforge.tree.nodes import Expr, OpExpr, ScalarArrayOpExpr

from .structures.relation import ViewStore
from .structures.value import ArrayShape, Composite, Shape


class Catalog:
    def __init__(self, data: PGData):
        self.views = ViewStore()
        self._types = data.types
        self._shapes: dict[Oid, Shape] = {}
        self.relations = dict(sources(data.types, self.shape))
        self._functions: dict[Oid, Function] = {
            r.oid: r for r in data.routines if isinstance(r, Function)
        }
        self._aggregates: dict[Oid, Aggregate] = {
            r.oid: r for r in data.routines if isinstance(r, Aggregate)
        }
        self._btree_cmp_ops: dict[Oid, BtreeCmpOp] = {
            c.opno: c for c in data.btree_cmps
        }
        self._comparison_support_fns: dict[tuple[Oid, Oid, Oid], Oid] = {
            (s.opfamily, s.lefttype, s.righttype): s.proc
            for s in data.cmp_support_functions
        }
        self._builtins = Builtins.load(data.major)

    def strict(self, funcid: Oid) -> bool:
        return self._functions[funcid].strict

    def never_null(self, funcid: Oid) -> bool:
        return funcid in self._builtins.never_null

    def null_when(self, funcid: Oid) -> NullWhen | None:
        return self._builtins.null_when.get(funcid)

    # when an aggregate of nargs arguments is NULL over a group's rows: the file's rule
    # (avg, sum(int4), string_agg, array_agg...), else what its parts say (_by_parts)
    def aggregate(self, aggfnoid: Oid, nargs: int) -> AggNull | None:
        found = self._builtins.aggregates.get(aggfnoid)
        if found is not None:
            return found
        a = self._aggregates[aggfnoid]
        return self._by_parts(a.transfn, a.initnull, a.finalfn, nargs)

    # when an aggregate over a window's frame is NULL: as over a group, but a window
    # whose frame head moves runs the aggregate's moving-aggregate implementation when
    # it has one (initialize_peragg), so both must give the rule (H.98). The file's
    # entries were read on both (sum(int4) counts its values in the moving one too)
    def window_aggregate(self, aggfnoid: Oid, nargs: int) -> AggNull | None:
        rule = self.aggregate(aggfnoid, nargs)
        a = self._aggregates[aggfnoid]
        if a.mtransfn is None or aggfnoid in self._builtins.aggregates:
            return rule
        moving = self._by_parts(a.mtransfn, a.minitnull, a.mfinalfn, nargs)
        return rule if moving == rule else None

    # what an aggregate's parts say about its NULL (pg_aggregate, nodeAgg.c): with no
    # final function and a strict transition function never NULL called, NULL when no
    # row has its arguments if it starts with no state (max: the first row with them
    # makes the state), never if it starts with one (count). None: unknown (stddev, an
    # ordered-set aggregate, a user's with a final function)
    def _by_parts(
        self, transfn: Oid, initnull: bool, finalfn: Oid | None, nargs: int
    ) -> AggNull | None:
        # once the state holds a value the step keeps one: a NULL row is skipped, and
        # the call never returns NULL
        keeps_value = self.strict(transfn) and self.never_null(transfn)
        if finalfn is not None or not keeps_value:
            return None
        if initnull:
            return AggNull.on_no_values(*range(nargs))
        return AggNull.never()

    # when a window function is NULL, as its C code says (the file): row_number never,
    # first_value(x) x on a row of the frame... None: one the file doesn't list
    # (lag(x), nth_value, a user's)
    def window_function(self, winfnoid: Oid) -> WindowNull | None:
        return self._builtins.window_functions.get(winfnoid)

    def fetch_strict(self, container: Oid) -> bool:
        match self._types[container]:
            case SubscriptableType(subscript=handler):
                return handler in self._builtins.fetch_strict
            # record[], a pseudo-type: its handler isn't kept, so its a[i] stays maybe
            # NULL (a domain never comes here: the parser subscripts its base type,
            # transformContainerType)
            case _:
                return False

    def volatile(self, funcid: Oid) -> bool:
        return self._functions[funcid].volatility is Volatility.VOLATILE

    def is_btree_cmp_op(self, op: OpExpr | ScalarArrayOpExpr):
        return op.opno in self._btree_cmp_ops

    def btree_cmp_op(self, opno: Oid):
        return self._btree_cmp_ops.get(opno)

    def cmp_support_fn(self, opfamily: Oid, lefttype: Oid, righttype: Oid) -> Oid:
        return self._comparison_support_fns[(opfamily, lefttype, righttype)]

    def shape_of(self, e: Expr) -> Shape:
        oid = expr_type(e)
        return "opaque" if oid is None else self.shape(oid)

    def shape(self, key: Oid) -> Shape:
        s = self._shapes.get(key)
        if s is None:
            t = self._unwrap_domain(key)

            match t:
                case CompositeType():
                    s = Composite(
                        tuple((a.name, self.shape(a.attr_type)) for a in t.attributes),
                        tuple(a.position for a in t.attributes),
                    )
                case ArrayType():
                    s = ArrayShape(self.shape(t.elemtype))
                case BaseType(oid=oid) if oid == BOOL_OID:
                    s = "boolean"
                case _:
                    s = "opaque"

            self._shapes[key] = s
        return s

    def is_row_type(self, e: Expr) -> bool:
        oid = expr_type(e)
        if oid is None:
            return False
        return oid == RECORD_OID or isinstance(self._unwrap_domain(oid), CompositeType)

    def domain_not_null(self, oid: Oid) -> bool:
        """whether oid is a domain NOT NULL, its own or a domain's it is over"""
        t = self._types.get(oid)
        return isinstance(t, DomainType) and t.notnull

    def _unwrap_domain(self, oid: Oid) -> PGType | None:
        """
        Unwrap domains down to the real type; None if the OID isn't in the register.
        """
        t = self._types.get(oid)
        while isinstance(t, DomainType):
            t = self._types.get(t.basetype)
        return t


@dataclass(frozen=True)
class Column:
    name: str
    oid: Oid
    shape: Shape
    nullable: bool


@dataclass(frozen=True)
class Table:
    oid: Oid
    shape: Composite
    columns: dict[str, Column]


@dataclass(frozen=True)
class View:
    oid: Oid
    shape: Composite
    columns: dict[str, Column]


def sources(
    register: PGTypeRegister, shp: Callable[[Oid], Shape]
) -> Generator[tuple[Oid, Table | View]]:
    for t in (_ for _ in register.values() if isinstance(_, CompositeType)):
        columns = {
            c.name: Column(c.name, c.attr_type, shp(c.attr_type), c.nullable)
            for c in t.attributes
        }
        # a composite type's own OID gives its row shape (Catalog.shape)
        row = cast(Composite, shp(t.oid))
        match t:
            case CompositeType(
                comp_kind=CompositeKind.TABLE
                | CompositeKind.PARTITIONED_TABLE
                | CompositeKind.FOREIGN_TABLE
                | CompositeKind.MATERIALIZED_VIEW
            ):
                yield t.relid, Table(t.oid, row, columns)

            case ViewType():
                yield t.relid, View(t.oid, row, columns)
