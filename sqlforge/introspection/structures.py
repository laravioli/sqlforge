from __future__ import annotations

from collections.abc import Iterable, Sequence
from dataclasses import dataclass
from enum import StrEnum
from functools import cached_property
from typing import TypedDict

from asyncpg.prepared_stmt import PreparedStatement
from msgspec import Struct, convert
from msgspec.structs import replace

from sqlforge.structures import TransformedSQL
from sqlforge.tree.enums import CompareType

type Oid = int
type PGTypeRegister = dict[Oid, PGType]


@dataclass(frozen=True)
class PGData:
    major: int
    prepared: Sequence[PreparedSQL]
    types: PGTypeRegister
    routines: Sequence[Routine]
    btree_cmps: Sequence[BtreeCmpOp]
    cmp_support_functions: Sequence[ComparisonSupportFunction]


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


class Function(Struct, frozen=True):
    oid: Oid
    strict: bool
    volatility: Volatility


class Aggregate(Struct, frozen=True):
    oid: Oid
    volatility: Volatility
    transfn: Oid
    initnull: bool
    finalfn: Oid | None
    mtransfn: Oid | None
    minitnull: bool
    mfinalfn: Oid | None


class WindowFunction(Struct, frozen=True):
    oid: Oid
    volatility: Volatility


type Routine = Function | Aggregate | WindowFunction


class BtreeCmpOp(Struct, frozen=True):
    opno: Oid
    opfamily: Oid  # smallest oid if several families
    cmptype: CompareType
    lefttype: Oid
    righttype: Oid


class ComparisonSupportFunction(Struct, frozen=True):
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
