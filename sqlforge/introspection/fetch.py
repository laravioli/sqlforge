from collections.abc import Sequence
from contextlib import asynccontextmanager
from typing import cast

import asyncpg
from asyncpg.prepared_stmt import PreparedStatement
from msgspec import convert
from msgspec.json import Decoder

from sqlforge.errors import IntrospectionError
from sqlforge.structures import QueryKind, TransformedSQL
from sqlforge.tree import SUPPORTED_MAJORS

from .stmt import (
    BTREE_COMPARISONS,
    COMPARISON_SUPPORT_FUNCTIONS,
    PREPARED_RESULT_TYPES,
    ROUTINES,
    STATEMENT_TREES,
    TREE_EXTENSION,
    TYPE_ENUM,
    TYPES,
)
from .structures import (
    Aggregate,
    ArrayType,
    BaseType,
    BtreeCmpOp,
    ComparisonSupportFunction,
    CompositeType,
    DomainType,
    EnumType,
    Function,
    Oid,
    PGAttribute,
    PGData,
    PGTypeRegister,
    PreparedSQL,
    PseudoType,
    RangeType,
    Routine,
    SubscriptableType,
    TypeKind,
    TypeRecord,
    ViewType,
    WindowFunction,
)

_ATTR_DECODER = Decoder(type=list[PGAttribute])
_PREPARE_ERRORS = (
    asyncpg.PostgresError,
    asyncpg.InterfaceError,
    asyncpg.InternalClientError,
)
_NO_ROWS = (QueryKind.EXEC, QueryKind.EXECMANY)


class Fetcher:
    def __init__(self, conn: asyncpg.Connection):
        self._conn = conn

    @classmethod
    async def fetch(cls, dsn: str | None, transformed: list[TransformedSQL]):
        async with get_conn(dsn) as conn:
            fetcher = cls(conn)
            return await fetcher._fetch(transformed)

    async def _fetch(self, transformed: list[TransformedSQL]) -> PGData:
        major = self._conn.get_server_version().major
        self._check_version(major)
        await self._check_extension()
        return PGData(
            major,
            prepared=await self._prepare_stmts(transformed),
            types=await self._fetch_types(),
            routines=await self._fetch_routines(),
            btree_cmps=await self._fetch_btree_cmps(),
            cmp_support_functions=await self._fetch_cmp_support_functions(),
        )

    def _check_version(self, major: int) -> None:
        if major not in SUPPORTED_MAJORS:
            versions = ", ".join(map(str, sorted(SUPPORTED_MAJORS)))
            raise IntrospectionError(
                f"sqlforge supports versions {versions} (not v{major})"
            )

    async def _check_extension(self):
        if not await self._conn.fetchval(TREE_EXTENSION):
            raise IntrospectionError("missing sqlforge tree extension")

    async def _prepare_stmts(self, sqls: list[TransformedSQL]) -> Sequence[PreparedSQL]:
        # this way prepared stmt are not gc'ed, avoiding I/O from asyncpg
        self._stmts: list[PreparedStatement] = []

        for sql in sqls:
            try:
                stmt = await self._conn.prepare(sql.text)
            except _PREPARE_ERRORS as e:
                raise IntrospectionError(f"{sql.origin}: {e}") from e
            if not stmt.get_attributes() and sql.kind not in _NO_ROWS:
                raise IntrospectionError(f"{sql.origin}: returns no column, use :exec")
            self._stmts.append(stmt)

        trees = await self._conn.fetch(
            STATEMENT_TREES, [stmt.get_name() for stmt in self._stmts]
        )
        return [
            PreparedSQL.from_fetch(source, prepared, r_oids, tree[0])
            for source, prepared, r_oids, tree in zip(
                sqls,
                self._stmts,
                await self._resolve_result_oids(self._stmts),
                trees,
                strict=True,
            )
        ]

    async def _resolve_result_oids(
        self, stmts: list[PreparedStatement]
    ) -> list[list[int]]:
        if not stmts:
            return []

        rows = await self._conn.fetch(
            PREPARED_RESULT_TYPES, [stmt.get_name() for stmt in stmts]
        )
        rows_by_name: dict[str, list[int]] = {
            r["name"]: r["result_types"] for r in rows
        }
        return [rows_by_name[stmt.get_name()] for stmt in stmts]

    async def _fetch_types(self):
        records = cast(list[TypeRecord], await self._conn.fetch(TYPES))
        enums = {r["oid"]: r["values"] for r in await self._conn.fetch(TYPE_ENUM)}
        return _convert_type_records(
            records,
            enums,
        )

    async def _fetch_routines(self) -> Sequence[Routine]:
        rows = await self._conn.fetch(ROUTINES)
        return [_convert_routine_record(r) for r in rows]

    async def _fetch_btree_cmps(self) -> Sequence[BtreeCmpOp]:
        rows = await self._conn.fetch(BTREE_COMPARISONS)
        return [convert(r, BtreeCmpOp) for r in rows]

    async def _fetch_cmp_support_functions(
        self,
    ) -> Sequence[ComparisonSupportFunction]:
        rows = await self._conn.fetch(COMPARISON_SUPPORT_FUNCTIONS)
        return [convert(r, ComparisonSupportFunction) for r in rows]


def _convert_type_records(
    recs: list[TypeRecord], enums: dict[Oid, list[str]]
) -> PGTypeRegister:

    register: PGTypeRegister = {}

    for rec in recs:
        kind = TypeKind(rec["kind"].decode())
        match kind:
            case TypeKind.BASE:
                # an array by PostgreSQL's test (IsTrueArrayType), a base type with a
                # subscript handler of its own (jsonb, point), or a plain one
                if rec["is_array"]:
                    cls = ArrayType
                elif rec["subscript"] is not None:
                    cls = SubscriptableType
                else:
                    cls = BaseType
                register[rec["oid"]] = cls.convert(rec, kind=kind)

            case TypeKind.COMPOSITE:
                assert rec["comp_kind"] is not None
                attributes = (
                    _ATTR_DECODER.decode(rec["attributes"]) if rec["attributes"] else []
                )
                comp_kind = rec["comp_kind"].decode()

                if comp_kind in ["v", "m"]:
                    register[rec["oid"]] = ViewType.convert(
                        rec,
                        kind=kind,
                        comp_kind=comp_kind,
                        attributes=attributes,
                    )
                else:
                    register[rec["oid"]] = CompositeType.convert(
                        rec,
                        kind=kind,
                        comp_kind=comp_kind,
                        attributes=attributes,
                    )

            case TypeKind.DOMAIN:
                register[rec["oid"]] = DomainType.convert(
                    rec,
                    kind=kind,
                )

            case TypeKind.ENUM:
                values = enums.get(rec["oid"], [])

                register[rec["oid"]] = EnumType.convert(
                    rec,
                    kind=kind,
                    values=values,
                )

            case TypeKind.PSEUDO_TYPE:
                register[rec["oid"]] = PseudoType.convert(rec, kind=kind)

            case TypeKind.RANGE | TypeKind.MULTI_RANGE:
                register[rec["oid"]] = RangeType.convert(
                    rec,
                    kind=kind,
                )

    return register


def _convert_routine_record(rec: asyncpg.Record) -> Routine:
    match rec["kind"]:
        case "a":
            return convert(rec, Aggregate)
        case "w":
            return convert(rec, WindowFunction)
        case _:
            return convert(rec, Function)


@asynccontextmanager
async def get_conn(dsn: str | None):
    try:
        conn = await asyncpg.connect(dsn=dsn, server_settings={"jit": "off"})
    except (OSError, asyncpg.PostgresError) as e:
        hint = (
            ""
            if dsn
            else " (no dsn configured; used PG* environment variables and defaults)"
        )
        raise ConnectionError(f"could not connect to PostgreSQL: {e}{hint}") from e
    try:
        yield conn
    finally:
        await conn.close()
