from __future__ import annotations

from sqlforge.codegen.asyncpg import Codegen
from sqlforge.config import Config
from sqlforge.inference.structures.result import AnalyzedSQL
from sqlforge.introspection.structures import PGTypeRegister


class Asyncpg:
    def __init__(self, cfg: Config):
        self.config = cfg

    def out(self, pg_types: PGTypeRegister, sqls: list[AnalyzedSQL]):
        return Codegen(pg_types, self.config.format).gen(sqls)
