from __future__ import annotations

from typing import TYPE_CHECKING

from msgspec import Struct
from pglast.parser import Token

from sqlforge.errors import DriverError
from sqlforge.utils import isidentifier

if TYPE_CHECKING:
    from .structures import SQL

_EOV_TOKEN = frozenset(
    {
        "IDENT",
        "UIDENT",
        "ICONST",
        "FCONST",
        "SCONST",
        "USCONST",
        "BCONST",
        "XCONST",
        "ASCII_41",
        "ASCII_93",
    }
)
_COMMENT_TOKEN = frozenset({"SQL_COMMENT", "C_COMMENT"})
_RESERVED_PARAMS = frozenset({"conn", "timeout", "record_class", "column", "args"})
_EDGE = Token(-2, -2, "EDGE", "NO_KEYWORD")


class Param(Struct):
    start: int
    end: int
    name: str

    def __post_init__(self):
        if not isidentifier(self.name) or self.name in _RESERVED_PARAMS:
            raise ValueError


def parameters(sql: SQL):
    txt = sql.statement
    tokens = [_EDGE, *(tk for tk in sql.tokens if tk.name not in _COMMENT_TOKEN), _EDGE]

    for before, left, tk, right in zip(tokens, tokens[1:], tokens[2:], tokens[3:]):
        match tk.name:
            case "ASCII_58" if _is_param(left, tk, right, before):
                name = _token_txt(txt, right)
                try:
                    yield Param(tk.start, right.end + 1, name)

                except ValueError:
                    raise DriverError(
                        f"{sql.origin}: {name!r} can't be a parameter name"
                    )

            case "PARAM":
                raise DriverError(
                    f"{sql.origin}: use :name parameters, not {_token_txt(txt, tk)}"
                )


def _is_param(left: Token, colon: Token, right: Token, before: Token):
    if not (_is_attached(colon, right) and _is_name(right)):
        return False

    return not _is_attached(left, colon) or not (
        _ends_value(left) or _is_subscript(left, before)
    )


def _is_attached(left: Token, right: Token):
    return left.end + 1 == right.start


def _is_name(token: Token) -> bool:
    return token.name == "IDENT" or token.kind != "NO_KEYWORD"


def _ends_value(token: Token) -> bool:
    return token.name in _EOV_TOKEN or token.kind != "NO_KEYWORD"


def _is_subscript(bracket: Token, before: Token) -> bool:
    return bracket.name == "ASCII_91" and _ends_value(before) and before.name != "ARRAY"


def _token_txt(stmt: str, token: Token):
    return stmt[token.start : token.end + 1]
