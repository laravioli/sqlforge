from __future__ import annotations

from collections.abc import Callable
from dataclasses import dataclass

from sqlforge.inference.catalog import Catalog
from sqlforge.inference.context import Context, Formula, Kind
from sqlforge.inference.structures.value import Value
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

    def __init__(self, ctx: Context, catalog: Catalog):
        self.ctx = ctx
        self._catalog = catalog
        self._cmps: dict[tuple[Order, Expr, Expr], tuple[Less, Equal, Greater]] = {}
        self._reusables: dict[Expr, bool] = {}
        self._aggregates: dict[Aggref, Value] = {}

    def aggregate(self, e: Aggref, read: Callable[[], Value]) -> Value:
        """keep equal aggregates on its group's row"""
        inputs = (
            *(t.expr for t in e.args or ()),
            *(e.aggdirectargs or ()),
            *((e.aggfilter,) if e.aggfilter is not None else ()),
        )
        if not all(map(self._reusable, inputs)):
            return read()
        found = self._aggregates.get(e)
        if found is None:
            found = self._aggregates[e] = read()
        return found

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
            case _:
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

    def _reusable(self, expr: Expr):
        """whitelist that allow storing a fact"""
        found = self._reusables.get(expr)
        if found is None:
            found = self._reusables[expr] = not any(map(self._may_differ, walk(expr)))
        return found

    def _may_differ(self, node: Node) -> bool:
        """whether two reads of node on one row may give two answers"""
        match node:
            # a subquery or CASE x WHEN's x depends on its place; an aggregate or a
            # window function on the rows around this one
            case SubLink() | Query() | CaseTestExpr() | Aggref() | WindowFunc():
                return True
            # the user's $1 never changes, a subquery's column (x IN (SELECT y)) does
            case Param(paramkind=kind):
                return kind != ParamKind.PARAM_EXTERN
            # a call or an operator runs a function, which may be declared volatile:
            # random(), or a user's function created without a word (PostgreSQL's
            # default). contain_volatile_functions reads the same nodes
            case (
                FuncExpr(funcid=oid)
                | OpExpr(opfuncid=oid)
                | DistinctExpr(opfuncid=oid)
                | NullIfExpr(opfuncid=oid)
                | ScalarArrayOpExpr(opfuncid=oid)
            ):
                return self._catalog.functions[oid].volatile
            # a column, a constant, a CASE: read twice on one row, the same answer
            case _:
                return False
