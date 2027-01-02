from collections.abc import Sequence
from functools import reduce
from typing import cast

from msgspec import Struct

from sqlforge.inference.catalog import Table, View
from sqlforge.inference.context import Context, Kind
from sqlforge.inference.executor.evaluator import Evaluator
from sqlforge.inference.structures.relation import Relation, Row
from sqlforge.inference.structures.value import Opaque
from sqlforge.tree.nodes import Expr, RangeTblFunction, TableFunc

from .env import Env
from .node import Root


class Scan(Struct, frozen=True):
    rtindex: int

    def __call__(self, env: Env) -> Row: ...


class SeqScan(Scan, frozen=True):
    table: Table

    def __call__(self, env: Env) -> Row:
        return Relation.from_table(env.ctx, self.table).stored(self.rtindex, self.table)


class ViewScan(Scan, frozen=True):
    view: View
    root: Root

    def __call__(self, env: Env) -> Row:
        return env.scope.view(self.view, self.rtindex, self.root)


class SubqueryScan(Scan, frozen=True):
    names: tuple[str, ...]
    root: Root

    def __call__(self, env: Env) -> Row:
        return env.scope.child(self.root, env).unstored(self.rtindex, self.names)


class FunctionScan(Scan, frozen=True):
    names: tuple[str, ...]
    functions: tuple[RangeTblFunction, ...]
    funcordinality: bool
    dropped: tuple[int, ...]

    @staticmethod
    def rows_from(ctx: Context, functions: Sequence[Relation]) -> Relation:
        if len(functions) == 1:
            return functions[0]
        # pads the shorter functions with NULLs, hence one MATCH variable per function
        has = [ctx.fresh(Kind.MATCH) for _ in functions]
        return Relation(
            ctx,
            tuple(c.null_when(~h) for f, h in zip(functions, has) for c in f.columns),
            ctx.any(has)
            & ctx.all(h.implies(f.invariant) for f, h in zip(functions, has)),
        )

    def __call__(self, env: Env) -> Row:
        ctx, ev = env.ctx, Evaluator(env)
        each: list[Relation] = []
        for f in self.functions:
            e = cast(Expr, f.funcexpr)  # the parser always sets it

            value = ev.eval(e)
            each.append(Relation(ctx, ev.feval.split(f, value), ev.gives_rows(e)))
        rel = self.rows_from(ctx, each)
        if self.funcordinality:
            rel = Relation(ctx, (*rel.columns, Opaque(ctx.false)), rel.invariant)
        return rel.unstored(self.rtindex, self.names, self.dropped)


class TableFuncScan(Scan, frozen=True):
    names: tuple[str, ...]
    tf: TableFunc

    def __call__(self, env: Env) -> Row:
        ev = Evaluator(env)
        return Relation(
            env.ctx, ev.table_columns(self.tf), ev.gives_rows(self.tf)
        ).unstored(self.rtindex, self.names)


class ValuesScan(Scan, frozen=True):
    names: tuple[str, ...]
    values_lists: tuple[tuple[Expr, ...], ...]

    def __call__(self, env: Env) -> Row:
        ev = Evaluator(env)
        lists = (
            Relation(env.ctx, tuple(ev.eval(x) for x in row), env.ctx.true)
            for row in self.values_lists
        )
        return reduce(Relation.union, lists).unstored(self.rtindex, self.names)


class CteScan(Scan, frozen=True):
    names: tuple[str, ...]
    ctelevelsup: int
    ctename: str
    root: Root

    def __call__(self, env: Env) -> Row:
        return (
            env.up(self.ctelevelsup)
            .scope.cte(self.ctename, self.root)
            .unstored(self.rtindex, self.names)
        )
