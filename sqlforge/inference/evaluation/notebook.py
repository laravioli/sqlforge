from __future__ import annotations

from collections.abc import Hashable
from dataclasses import dataclass
from typing import Literal

from sqlforge.inference.context import Context, Formula, Kind
from sqlforge.tree.nodefuncs import walk
from sqlforge.tree.nodes import (
    Aggref,
    FuncExpr,
    Node,
    Query,
    SubLink,
    WindowFunc,
)

from .syntax import Comparison

# HOLDS: a boolean expression the engine has no rule for is true, the same at each use
PRED = "pred"

type HoldFact = Literal["pred"]

# COMPARE
_EQ = "eq"
_LT = "lt"


@dataclass
class Notebook:
    """
    Store some reusable facts about a row, from their creation to the end of a scope\n
    If a fact is not reusable, a new var is returned instead.
    """

    def __init__(self, ctx: Context):
        self.ctx = ctx
        self._vars: dict[tuple[Hashable, ...], Formula] = {}
        # by node: the node is kept with its value, so that its id can't be reused meanwhile
        self._reusables: dict[Node, tuple[Node, bool]] = {}

    def _var(self, fact: tuple[str, *tuple[Node, ...]], kind: Kind) -> Formula:
        tag, *operands = fact
        k = (tag, *operands)
        var = self._vars.get(k)
        if var is None:
            var = self._vars[k] = self.ctx.fresh(kind)
        return var

    def compare(
        self,
        op: Comparison,
        left: Node,
        right: Node,
    ) -> Formula:
        """
        comparison fact
        """
        if not (self._reusable(left) and self._reusable(right)):
            return self.ctx.fresh(Kind.TRUTH)
        less, equal, greater = self._order(left, right)
        match op:
            case "=":
                return equal
            case "<>":
                return ~equal
            case "<":
                return less
            case ">":
                return greater
            case "<=":
                return ~greater
            case ">=":
                return ~less

    def _order(self, left: Node, right: Node) -> tuple[Formula, Formula, Formula]:
        if left == right:
            return self.ctx.false, self.ctx.true, self.ctx.false

        first, second = sorted((left, right), key=hash)
        equal = self._var((_EQ, first, second), Kind.TRUTH)
        below = self._var((_LT, first, second), Kind.TRUTH)
        less, greater = ~equal & below, ~equal & ~below
        return (less, equal, greater) if first is left else (greater, equal, less)

    def holds(self, tag: HoldFact, *operands: Node):
        """
        2-valued boolean fact
        """

        if not all(self._reusable(o) for o in operands):
            return self.ctx.fresh(Kind.TRUTH)
        return self._var((tag, *operands), Kind.TRUTH)

    def _reusable(self, expr: Node):
        """whitelist that allow storing a fact"""
        # only an expression with the same value at each evaluation shares facts: no
        # subquery, no volatile call
        found = self._reusables.get(expr)
        if found is None:
            # rewritten tree: a call's routine (FuncExpr.funcid) says whether it may give
            # another value at each call (pg_proc.provolatile); until then, no call (a cast
            # that runs a function is a call)
            reusable = not any(
                isinstance(n, (SubLink, Query, FuncExpr, Aggref, WindowFunc))
                for n in walk(expr)
            )
            found = self._reusables[expr] = (expr, reusable)
        return found[1]
