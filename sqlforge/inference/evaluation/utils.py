from __future__ import annotations

from collections.abc import Sequence

from sqlglot import exp

from sqlforge.inference.context import Formula
from sqlforge.inference.relation import AbstractType, Array, Col

from .structures import Opaque, Scalar, Value
from .syntax import is_empty_value


def to_col(v: Value) -> Col:
    return Col(v.null, v.type)


def to_value(type: AbstractType, null: Formula, key: exp.Expr):
    match type:
        case "scalar" | "untyped" | Array():
            return Scalar(null, type, key)
        case _:
            return Opaque(null, type, key)


def same_type(options: Sequence[tuple[exp.Expr, AbstractType]]) -> AbstractType:
    """CASE, COALESCE, ARRAY[...]: the type of every option that may give a value"""
    types: set[AbstractType] = {s for x, s in options if not is_empty_value(x)}
    return types.pop() if len(types) == 1 else "unknown"
