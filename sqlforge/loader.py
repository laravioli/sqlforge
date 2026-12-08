from __future__ import annotations

import re
from keyword import iskeyword
from pathlib import Path

from pglast.parser import ParseError, Token, scan, split

from .config import Config
from .errors import LoaderError
from .structures import *

# Regex Metadata

H = r"[^\S\r\n]*:[^\S\r\n]*"
METADATA = rf"""
name
{H}
(?P<name>\w+)
{H}
(?P<kind>\w+)
"""
META_PATTERN = re.compile(METADATA, re.VERBOSE)


# Loader


def load_sql(cfg: Config) -> list[SQL]:
    sqls: list[SQL] = []
    for s in cfg.sources:
        sqls.extend(_load_from_source(s))
    return sqls


def _load_from_source(src: Path) -> list[SQL]:
    files = _validate_files(src, [src] if src.is_file() else sorted(src.rglob("*.sql")))
    return [sql for f in files for sql in _load_file(src, f)]


_COMMENTS = ("SQL_COMMENT", "C_COMMENT")  # the scanner's -- ... and /* ... */


def _load_file(src: Path, file: Path) -> list[SQL]:
    try:
        text = file.read_text(encoding="utf-8")
        cuts = split(text, with_parser=False, only_slices=True)
        statements = [(text[cut], scan(text[cut])) for cut in cuts]
    except (ParseError, UnicodeDecodeError) as e:
        raise LoaderError(f"{file}: {e}") from e

    sqls = [_load_query(*s, Origin(src, file, i)) for i, s in enumerate(statements)]
    _check_fn_dup_name(file, sqls)

    return sqls


def _load_query(statement: str, tokens: list[Token], origin: Origin):
    first = next(i for i, t in enumerate(tokens) if t.name not in _COMMENTS)

    for t in tokens[first:]:
        if t.name in _COMMENTS and META_PATTERN.fullmatch(_comment(statement, t)):
            written = statement[t.start : t.end + 1]
            raise LoaderError(f"{origin}: missing ';' before {written!r}")

    for t in tokens[:first]:
        if match := META_PATTERN.fullmatch(_comment(statement, t)):  # the first one
            return SQL(
                name=_validate_fn_name(match["name"], origin),
                origin=origin,
                kind=_validate_fn_kind(match["kind"], origin),
                statement=statement,
                tokens=tuple(tokens[first:]),
            )

    raise LoaderError(
        f'{origin}: missing metadata comment, expected e.g. "-- name: get_user :one"'
    )


def _comment(statement: str, token) -> str:
    """a comment token's text, without -- or /* */"""
    written = statement[token.start : token.end + 1]  # a token's end is inclusive
    return (written[2:] if token.name == "SQL_COMMENT" else written[2:-2]).strip()


# Validation


def _validate_files(src: Path, files: list[Path]):
    for file in files:
        parts = file.relative_to(src.parent).with_suffix("").parts
        if not all(n.isidentifier() and not iskeyword(n) for n in parts):
            raise LoaderError(f"{file}: {'.'.join(parts)} is not an importable module")

    return files


def _validate_fn_name(name: str, origin: Origin):
    if not name.isidentifier() or iskeyword(name.lower()):
        raise LoaderError(f"{origin}: {name!r} is not a valid function name")
    return name


def _validate_fn_kind(kind: str, origin: Origin):
    try:
        query_kind = QueryKind(kind)
    except ValueError:
        valid = ", ".join(k.value for k in QueryKind)
        raise LoaderError(
            f"{origin}: unknown kind {kind!r} (expected one of: {valid})"
        ) from None
    return query_kind


def _check_fn_dup_name(filepath: Path, sqls: list[SQL]):
    seen = set()
    for sql in sqls:
        name = sql.name.lower()
        if name in seen:
            raise LoaderError(f"{filepath}: duplicate query name {sql.name!r}")
        seen.add(name)
