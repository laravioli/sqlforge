from __future__ import annotations

from collections.abc import Iterable
from dataclasses import dataclass
from enum import StrEnum
from functools import cached_property
from typing import Literal, TypedDict

from asyncpg.prepared_stmt import PreparedStatement
from msgspec import Struct, convert
from msgspec.structs import replace

from sqlforge.structures import TransformedSQL

type Oid = int
type PGTypeRegister = dict[Oid, PGType]


class TypeRecord(TypedDict):
    oid: int
    ns: str
    name: str
    kind: bytes
    comp_kind: bytes | None
    query: str | None
    basetype: int | None
    basetype_name: str | None
    elemtype: int
    elemtype_name: str
    category: str
    range_subtype: int | None
    range_subtype_name: str | None
    attrtypoids: list[int] | None
    attributes: str | None
    depth: int


class EnumRecord(TypedDict):
    oid: int
    schema_name: str
    type_name: str
    values: list[str]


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


class PGColumnResult(Struct):
    pass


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


class PseudoType(PGType):
    pass  # record, void, …: no structure


class ArrayType(PGType):
    elemtype: Oid


class RangeType(PGType):
    range_subtype: int


class CompositeType(PGType):
    comp_kind: CompositeKind
    attributes: list[PGAttribute]


class ViewType(CompositeType):
    query: str

    def update_nulls(self, nulls: Iterable[bool]):
        return replace(
            self,
            attributes=[
                replace(a, nullable=n)
                for a, n in zip(self.attributes, nulls, strict=True)
            ],
        )


class DomainType(PGType):
    # TODO: add pg_type.typnotnull
    basetype: Oid  # reference to the underlying type


class EnumType(PGType):
    values: list[str]


class PGCall(Struct, frozen=True):
    schema: str
    name: str
    kind: str
    strict: bool
    nargs: int
    packed: bool
    retset: bool
    immutable: bool
    returns: Literal["scalar", "range", "array", "row", "other"]
    builtin_too: bool


@dataclass(frozen=True)
class PreparedSQL:
    source: TransformedSQL
    param_oids: tuple[int, ...]
    results: tuple[R, ...]

    @property
    def is_empty(self):
        return len(self.results) == 0

    @cached_property
    def oids(self):
        return set(self.param_oids) | {r.oid for r in self.results}

    @cached_property
    def name(self):
        return self.source.name

    @cached_property
    def origin(self):
        return self.source.origin

    @classmethod
    def from_fetch(
        cls, source: TransformedSQL, stmt: PreparedStatement, result_oids: list[Oid]
    ):
        return cls(
            source,
            tuple(param.oid for param in stmt.get_parameters()),
            tuple(R(a.name, o) for a, o in zip(stmt.get_attributes(), result_oids)),
        )


class R(Struct, frozen=True):
    name: str
    oid: int
