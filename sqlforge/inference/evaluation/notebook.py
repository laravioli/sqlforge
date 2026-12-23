from __future__ import annotations

from collections.abc import Hashable
from dataclasses import dataclass
from typing import Literal

from sqlforge.inference.context import Context, Formula, Kind
from sqlforge.introspection.structures import Oid
from sqlforge.tree.enums import CompareType, ParamKind
from sqlforge.tree.nodefuncs import walk
from sqlforge.tree.nodes import (
    Aggref,
    CaseTestExpr,
    DistinctExpr,
    Expr,
    FuncExpr,
    Node,
    NullIfExpr,
    OpExpr,
    Param,
    Query,
    ScalarArrayOpExpr,
    SubLink,
    WindowFunc,
)

PRED = "pred"
FIRST_USER_OID = 16384

type HoldFact = Literal["pred"]
type Order = tuple[Oid, Oid]  # (family,collation)
type Less = Formula
type Equal = Formula
type Greater = Formula


@dataclass
class Notebook:
    """
    Store some reusable facts about a row, from their creation to the end of a scope\n
    If a fact is not reusable, a new var is returned instead.
    """

    def __init__(self, ctx: Context):
        self.ctx = ctx
        self._vars: dict[tuple[Hashable, ...], Formula] = {}
        self._cmps: dict[tuple[Order, Expr, Expr], tuple[Less, Equal, Greater]] = {}
        self._reusables: dict[Expr, bool] = {}

    def _var(self, fact: tuple[str, *tuple[Expr, ...]], kind: Kind) -> Formula:
        tag, *operands = fact
        k = (tag, *operands)
        var = self._vars.get(k)
        if var is None:
            var = self._vars[k] = self.ctx.fresh(kind)
        return var

    def compare(
        self, order: Order, cmptype: CompareType, left: Expr, right: Expr
    ) -> Formula:
        if not (self._reusable(left) and self._reusable(right)):
            return self.ctx.fresh(Kind.TRUTH)
        less, equal, greater = self._compare(order, left, right)
        match cmptype:
            case CompareType.COMPARE_LT:
                return less
            case CompareType.COMPARE_LE:
                return ~greater
            case CompareType.COMPARE_EQ:
                return equal
            case CompareType.COMPARE_GE:
                return ~less
            case CompareType.COMPARE_GT:
                return greater
            case CompareType.COMPARE_NE:
                return ~equal
        raise AssertionError()

    def _compare(
        self, order: Order, left: Expr, right: Expr
    ) -> tuple[Less, Equal, Greater]:
        """left's place against right's: x = x is true, and a pair met the other way
        round has the same facts, its sides swapped (a < b is b > a)"""
        if left == right:
            return self.ctx.false, self.ctx.true, self.ctx.false
        swapped = self._cmps.get((order, right, left))
        if swapped is not None:
            less, equal, greater = swapped
            return greater, equal, less
        cmp = self._cmps.get((order, left, right))
        if cmp is None:
            equal, below = self.ctx.fresh(Kind.TRUTH), self.ctx.fresh(Kind.TRUTH)
            cmp = (~equal & below, equal, ~equal & ~below)
            self._cmps[(order, left, right)] = cmp
        return cmp

    def holds(self, tag: HoldFact, *operands: Expr):
        """
        2-valued boolean fact
        """
        if not all(self._reusable(o) for o in operands):
            return self.ctx.fresh(Kind.TRUTH)
        return self._var((tag, *operands), Kind.TRUTH)

    def _reusable(self, expr: Expr):
        """whitelist that allow storing a fact"""
        found = self._reusables.get(expr)
        if found is None:
            found = self._reusables[expr] = not any(map(_may_differ, walk(expr)))
        return found


def _may_differ(node: Node) -> bool:
    """whether two reads of node on one row may give two answers"""
    # will change with functions feature
    match node:
        # a call may be volatile, a subquery or CASE x WHEN's x depends on its place
        case (
            SubLink() | Query() | FuncExpr() | Aggref() | WindowFunc() | CaseTestExpr()
        ):
            return True
        # the user's $1 never changes, a subquery's column (x IN (SELECT y)) does
        case Param(paramkind=kind):
            return kind != ParamKind.PARAM_EXTERN
        # an operator runs a function: only a user's may be volatile
        case (
            OpExpr(opno=oid)
            | DistinctExpr(opno=oid)
            | NullIfExpr(opno=oid)
            | ScalarArrayOpExpr(opno=oid)
        ):
            return oid >= FIRST_USER_OID
    return False
