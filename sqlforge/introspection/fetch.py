from collections.abc import Sequence
from contextlib import asynccontextmanager
from functools import cached_property
from typing import cast

import asyncpg
from asyncpg.prepared_stmt import PreparedStatement
from msgspec import convert
from msgspec.json import Decoder

from sqlforge.config import SUPPORTED_MAJORS
from sqlforge.errors import IntrospectionError
from sqlforge.structures import QueryKind, TransformedSQL

from .builtins import Builtins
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
    BtreeOp,
    CompositeType,
    DomainType,
    EnumType,
    Function,
    Oid,
    PGAggRegister,
    PGAttribute,
    PGBtreeOpRegister,
    PGData,
    PGRFnRegister,
    PGSupportRegister,
    PGTypeRegister,
    PGWinRegister,
    PreparedSQL,
    PseudoType,
    RangeType,
    SubscriptableType,
    SupportRecord,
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
    def __init__(self, conn: asyncpg.Connection, major: int):
        self._conn = conn
        self._major = major

    @cached_property
    def _builtins(self):
        return Builtins.load(self._major)

    @classmethod
    async def fetch(cls, dsn: str | None, transformed: list[TransformedSQL]):
        async with get_conn(dsn) as conn:
            major = conn.get_server_version().major

            if major not in SUPPORTED_MAJORS:
                raise IntrospectionError(
                    f"sqlforge supports versions "
                    f"{', '.join(map(str, sorted(SUPPORTED_MAJORS)))} (not v{major})"
                )

            if not await conn.fetchval(TREE_EXTENSION):
                raise IntrospectionError("missing sqlforge tree extension")

            fetcher = cls(conn, major)
            return await fetcher._fetch(transformed)

    async def _fetch(self, transformed: list[TransformedSQL]) -> PGData:
        prepared = await self._prepare_stmts(transformed)
        types = await self._build_type_register()
        fns, aggs, wins = await self._build_routine_registers()
        ops = await self._build_op_register()
        supports = await self._build_support_register(fns)
        return PGData(
            self._major,
            prepared=prepared,
            types=types,
            functions=fns,
            aggregates=aggs,
            window_functions=wins,
            btree_ops=ops,
            supports=supports,
        )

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

        records = await self._conn.fetch(
            PREPARED_RESULT_TYPES, [stmt.get_name() for stmt in stmts]
        )
        records_by_name: dict[str, list[int]] = {
            r["name"]: r["result_types"] for r in records
        }
        return [records_by_name[stmt.get_name()] for stmt in stmts]

    async def _build_type_register(self):
        records = cast(Sequence[TypeRecord], await self._conn.fetch(TYPES))
        enums = {r["oid"]: r["values"] for r in await self._conn.fetch(TYPE_ENUM)}
        return self._convert_type_records(
            records,
            enums,
        )

    async def _build_routine_registers(
        self,
    ) -> tuple[PGRFnRegister, PGAggRegister, PGWinRegister]:
        records = await self._conn.fetch(ROUTINES)
        return self._convert_routine_records(records)

    async def _build_op_register(self) -> PGBtreeOpRegister:
        records = await self._conn.fetch(BTREE_COMPARISONS)
        return {r["opno"]: convert(r, BtreeOp) for r in records}

    async def _build_support_register(self, fns: PGRFnRegister) -> PGSupportRegister:
        supports: PGSupportRegister = {}
        records = cast(
            Sequence[SupportRecord],
            await self._conn.fetch(COMPARISON_SUPPORT_FUNCTIONS),
        )

        for r in records:
            idx = (r["opfamily"], r["lefttype"], r["righttype"])
            supports[idx] = fns[r["proc"]]

        return supports

    def _convert_type_records(
        self, recs: Sequence[TypeRecord], enums: dict[Oid, list[str]]
    ) -> PGTypeRegister:

        register: PGTypeRegister = {}

        for rec in recs:
            kind = TypeKind(rec["kind"].decode())
            match kind:
                case TypeKind.BASE:
                    if rec["subscript"] is not None:
                        cls = ArrayType if rec["is_array"] else SubscriptableType
                        strict = rec["subscript"] in self._builtins.fetch_strict
                        register[rec["oid"]] = cls.convert(
                            rec, kind=kind, fetch_strict=strict
                        )
                    else:
                        register[rec["oid"]] = BaseType.convert(rec, kind=kind)

                case TypeKind.COMPOSITE:
                    assert rec["comp_kind"] is not None
                    attributes = (
                        _ATTR_DECODER.decode(rec["attributes"])
                        if rec["attributes"]
                        else []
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
                    if rec["is_array"]:
                        strict = rec["subscript"] in self._builtins.fetch_strict
                        register[rec["oid"]] = ArrayType.convert(
                            rec, kind=kind, fetch_strict=strict
                        )
                    else:
                        register[rec["oid"]] = PseudoType.convert(rec, kind=kind)

                case TypeKind.RANGE | TypeKind.MULTI_RANGE:
                    register[rec["oid"]] = RangeType.convert(
                        rec,
                        kind=kind,
                    )

        return register

    def _convert_routine_records(
        self,
        recs: Sequence[asyncpg.Record],
    ) -> tuple[PGRFnRegister, PGAggRegister, PGWinRegister]:

        fns: PGRFnRegister = {}
        aggs: PGAggRegister = {}
        wins: PGWinRegister = {}

        for rec in recs:
            match rec["kind"]:
                case "a":
                    aggs[rec["oid"]] = Aggregate.convert(
                        rec,
                        transfn=fns[rec["transfn"]],
                        mtransfn=fns[rec["mtransfn"]]
                        if rec["mtransfn"] is not None
                        else None,
                        return_null=self._builtins.aggregates.get(rec["oid"]),
                    )
                case "w":
                    wins[rec["oid"]] = WindowFunction.convert(
                        rec,
                        return_null=self._builtins.window_functions.get(rec["oid"]),
                    )
                case _:
                    rules = (
                        self._builtins.set_returning
                        if rec["retset"]
                        else self._builtins.functions
                    )
                    fns[rec["oid"]] = Function.convert(
                        rec, return_null=rules.get(rec["oid"])
                    )

        return fns, aggs, wins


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
