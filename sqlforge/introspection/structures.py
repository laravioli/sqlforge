from __future__ import annotations

from collections.abc import Iterable, Sequence
from dataclasses import dataclass
from enum import StrEnum
from functools import cached_property
from typing import TypedDict

from asyncpg import Record
from asyncpg.prepared_stmt import PreparedStatement
from msgspec import Struct, convert
from msgspec.structs import replace

from sqlforge.structures import TransformedSQL
from sqlforge.tree.enums import CompareType

from .builtins import AggNull, FnNull, NoRowWithAll, SRFNull, WindowNull

type Oid = int
type PGTypeRegister = dict[Oid, PGType]
type PGRFnRegister = dict[Oid, Function]
type PGAggRegister = dict[Oid, Aggregate]
type PGWinRegister = dict[Oid, WindowFunction]
type PGBtreeOpRegister = dict[Oid, BtreeOp]
type PGSupportRegister = dict[tuple[Oid, Oid, Oid], Function]


@dataclass(frozen=True)
class PGData:
    major: int
    prepared: Sequence[PreparedSQL]
    types: PGTypeRegister
    functions: PGRFnRegister
    aggregates: PGAggRegister
    window_functions: PGWinRegister
    btree_ops: PGBtreeOpRegister
    supports: PGSupportRegister


class TypeRecord(TypedDict):
    oid: int
    ns: str
    name: str
    kind: bytes
    comp_kind: bytes | None
    relid: int | None
    basetype: int | None
    notnull: bool
    elemtype: int
    is_array: bool
    range_subtype: int | None
    attributes: str | None
    subscript: int | None


class TypeKind(StrEnum):
    BASE = "b"
    COMPOSITE = "c"
    DOMAIN = "d"
    ENUM = "e"
    PSEUDO_TYPE = "p"
    RANGE = "r"
    MULTI_RANGE = "m"


class CompositeKind(StrEnum):
    TABLE = "r"
    INDEX = "i"
    SEQUENCE = "S"
    TOAST = "t"
    VIEW = "v"
    MATERIALIZED_VIEW = "m"
    TYPE = "c"
    FOREIGN_TABLE = "f"
    PARTITIONED_TABLE = "p"
    PARTITIONED_INDEX = "I"


class PGAttribute(Struct):
    attr_type: Oid
    name: str
    position: int
    nullable: bool


class PGType(Struct):
    oid: Oid
    ns: str
    name: str
    kind: TypeKind

    @property
    def is_user_defined(self):
        return self.ns not in ["pg_catalog", "information_schema"]

    @classmethod
    def convert(cls, rec: TypeRecord, **kwargs):
        # smart constructor
        return convert(dict(rec) | kwargs, cls)


class BaseType(PGType):
    pass


class SubscriptableType(BaseType):
    subscript: Oid
    fetch_strict: bool


class PseudoType(PGType):
    pass  # record, void, …: no structure


class ArrayType(SubscriptableType):
    elemtype: Oid


class RangeType(PGType):
    range_subtype: int


class CompositeType(PGType):
    comp_kind: CompositeKind
    attributes: list[PGAttribute]
    relid: Oid


class ViewType(CompositeType):
    def update_nulls(self, nulls: Iterable[bool]):
        return replace(
            self,
            attributes=[
                replace(a, nullable=n)
                for a, n in zip(self.attributes, nulls, strict=True)
            ],
        )


class DomainType(PGType):
    basetype: Oid
    notnull: bool


class EnumType(PGType):
    values: list[str]


class PGRoutine(Struct, frozen=True):
    oid: Oid
    volatility: Volatility

    @property
    def volatile(self):
        return self.volatility is Volatility.VOLATILE

    @classmethod
    def convert(cls, rec: Record, **kwargs):
        return convert(dict(rec) | kwargs, cls)


class Function(PGRoutine, frozen=True):
    strict: bool
    return_null: FnNull | SRFNull | None
    out: tuple[Oid, ...]


class Aggregate(PGRoutine, frozen=True):
    transfn: Function
    initnull: bool
    finalfn: Oid | None
    mtransfn: Function | None
    minitnull: bool
    mfinalfn: Oid | None
    moving_forced: bool
    return_null: AggNull | None

    @property
    def rule(self) -> AggNull | None:
        """the hand-written or catalog's rule."""
        if self.return_null is not None:
            return self.return_null
        tf = self.transfn
        if tf.strict and tf.return_null == "never_null" and self.finalfn is None:
            return NoRowWithAll() if self.initnull else "never_null"
        return None

    @property
    def win_rule(self) -> tuple[AggNull | None, AggNull | None]:
        """the rule over a window"""
        plain = self.rule
        if self.return_null is not None or self.mtransfn is None:
            return plain, plain
        if (
            self.mtransfn.strict
            and self.mtransfn.return_null == "never_null"
            and self.mfinalfn is None
        ):
            moving = NoRowWithAll() if self.minitnull else "never_null"
        else:
            moving = None
        if self.moving_forced:
            return moving, moving
        return plain, (plain if moving == plain else None)


class WindowFunction(PGRoutine, frozen=True):
    return_null: WindowNull | None


class BtreeOp(Struct, frozen=True):
    opno: Oid
    opfamily: Oid  # smallest oid if several families
    cmptype: CompareType
    lefttype: Oid
    righttype: Oid


class SupportRecord(TypedDict):
    opfamily: Oid
    lefttype: Oid
    righttype: Oid
    proc: Oid


class Volatility(StrEnum):
    IMMUTABLE = "i"
    STABLE = "s"
    VOLATILE = "v"


@dataclass(frozen=True)
class PreparedSQL:
    source: TransformedSQL
    param_oids: tuple[int, ...]
    results: tuple[Res, ...]
    tree: str | None

    @property
    def is_empty(self):
        return len(self.results) == 0

    @cached_property
    def name(self):
        return self.source.name

    @cached_property
    def origin(self):
        return self.source.origin

    @classmethod
    def from_fetch(
        cls,
        source: TransformedSQL,
        stmt: PreparedStatement,
        result_oids: list[Oid],
        tree: str | None,
    ):
        return cls(
            source,
            tuple(param.oid for param in stmt.get_parameters()),
            tuple(Res(a.name, o) for a, o in zip(stmt.get_attributes(), result_oids)),
            tree,
        )


class Res(Struct, frozen=True):
    name: str
    oid: int
