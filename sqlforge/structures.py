from __future__ import annotations

from dataclasses import dataclass
from enum import StrEnum
from pathlib import Path

from pglast.parser import Token

from .params import parameters


class QueryKind(StrEnum):
    ONE = "one"  # fetchrow
    MANY = "many"  # fetch
    FETCHMANY = "fetchmany"  # fetchmany
    FETCHVAL = "fetchval"  # fetchval
    EXEC = "exec"  # exec
    EXECMANY = "execmany"  # execmany


@dataclass(frozen=True, slots=True)
class Origin:
    src: Path
    file: Path
    index: int

    def __str__(self) -> str:
        return f"{self.file} (statement {self.index + 1})"

    @property
    def depth(self) -> int:
        return len(self.file.relative_to(self.src.parent).parts)


@dataclass(frozen=True, slots=True)
class SQL:
    name: str
    origin: Origin
    kind: QueryKind
    statement: str
    tokens: tuple[Token, ...]

    @property
    def text(self) -> str:
        return self.statement[self.tokens[0].start : self.tokens[-1].end + 1]

    def __str__(self):
        return self.text

    def transform(self):
        out: list[str] = []
        params: dict[str, int] = {}
        copied = self.tokens[0].start

        for p in parameters(self):
            n = params.setdefault(p.name, len(params) + 1)
            out.append(f"{self.statement[copied : p.start]}${n}")
            copied = p.end
        text = "".join(out) + self.statement[copied : self.tokens[-1].end + 1]
        return TransformedSQL(self.name, self.origin, self.kind, text, params)


@dataclass(frozen=True, slots=True)
class TransformedSQL:
    name: str
    origin: Origin
    kind: QueryKind
    text: str
    params: dict[str, int]
