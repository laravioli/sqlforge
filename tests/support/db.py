"""One asyncpg connection, used from synchronous test code."""

from __future__ import annotations

import asyncio
from collections.abc import Coroutine
from typing import Any, Final

import asyncpg

TREE: Final = "SELECT pg_catalog.sqlforge_tree($1)"


class Db:
    def __init__(self, dsn: str) -> None:
        self.loop = asyncio.new_event_loop()
        # a runaway query fails, it doesn't hang
        settings = {"jit": "off", "statement_timeout": "5s"}
        self.conn: asyncpg.Connection = self.run(
            asyncpg.connect(dsn, server_settings=settings)
        )

    def run[T](self, coro: Coroutine[Any, Any, T]) -> T:
        return self.loop.run_until_complete(coro)

    def execute(self, sql: str, *args: object) -> str:
        return self.run(self.conn.execute(sql, *args))

    def fetch(self, sql: str, *args: object) -> list[asyncpg.Record]:
        return self.run(self.conn.fetch(sql, *args))

    def fetchrow(self, sql: str, *args: object) -> asyncpg.Record | None:
        return self.run(self.conn.fetchrow(sql, *args))

    def fetchval(self, sql: str, *args: object) -> Any:
        return self.run(self.conn.fetchval(sql, *args))

    def tree(self, sql: str) -> str | None:
        """sql's tree from the sqlforge_tree extension: the query its prepare kept"""
        statement = self.run(self.conn.prepare(sql))
        return self.fetchval(TREE, statement.get_name())

    def close(self) -> None:
        self.run(self.conn.close())
        self.loop.close()
