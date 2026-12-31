from __future__ import annotations

from functools import reduce
from typing import Protocol

from msgspec import Struct
from msgspec.structs import replace

from sqlforge.inference.catalog import Catalog, View
from sqlforge.inference.context import Context, Formula
from sqlforge.inference.structures.relation import Relation, Row, RtIndex, Subquery
from sqlforge.inference.structures.value import Record
from sqlforge.tree.nodes import Expr, Query

from .notebook import Notebook


class ScopeProtocol(Protocol):
    query: Query
    side: list[Formula]

    def view(self, view: View, rtindex: int, query: Query) -> Row: ...

    def subquery(self, expr: Query, env: Env) -> Subquery: ...

    def cte(self, name: str) -> Relation: ...

    def child(self, stmt: Query, outer: Env | None) -> Relation: ...


class Env(Struct, frozen=True):
    """
    A view of the current row and his context, at this point of evaluation
    """

    scope: ScopeProtocol
    ctx: Context
    catalog: Catalog
    notebook: Notebook
    row: Row
    outer: Env | None

    def bind(self, row: Row) -> Env:
        return replace(self, row=row)

    def extend(self, *rows: Row) -> Env:
        row = reduce(Row.cross, (self.row, *rows))
        return replace(self, row=row)

    def item(self, rtindex: RtIndex, levelsup: int) -> Record:
        """
        the whole row of FROM item rtindex of the query levelsup queries up
        """
        return self.up(levelsup).row.items[rtindex]

    def up(self, levels: int) -> Env:
        match self.outer:
            case Env() as outer if levels:
                return outer.up(levels - 1)
            case _:
                return self


class ProjectSet(Env, frozen=True):
    """
    The evaluation inside a ProjectSet node: each set-returning call run in it, with whether
    the call has a row on the row evaluated (ProjectSetState.elemdone). The row stays the
    node's input, a group for the calls over aggregates
    """

    calls: tuple[tuple[Expr, Formula], ...]
