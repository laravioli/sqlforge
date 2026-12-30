from __future__ import annotations

from dataclasses import dataclass
from functools import reduce
from typing import Protocol

from sqlforge.inference.catalog import Catalog
from sqlforge.inference.context import Context, Formula
from sqlforge.inference.structures.relation import Relation, Row, RtIndex, Subquery
from sqlforge.inference.structures.value import Record
from sqlforge.tree.nodes import Expr, Query

from .notebook import Notebook


class AnalyzerProtocol(Protocol):
    query: Query
    ctx: Context
    catalog: Catalog
    notebook: Notebook

    def subquery(self, expr: Query, env: Env) -> Subquery: ...

    def cte(self, name: str) -> Relation: ...


@dataclass(frozen=True, slots=True)
class Env:
    """
    A view of the current row, at this point of evaluation
    """

    analyzer: AnalyzerProtocol
    row: Row
    outer: Env | None

    def bind(self, row: Row) -> Env:
        return Env(self.analyzer, row, self.outer)

    def extend(self, *rows: Row) -> Env:
        row = reduce(Row.cross, (self.row, *rows))
        return Env(self.analyzer, row, self.outer)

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


@dataclass(frozen=True, slots=True)
class ProjectSet(Env):
    """
    The evaluation inside a ProjectSet node: each set-returning call run in it, with whether
    the call has a row on the row evaluated (ProjectSetState.elemdone). The row stays the
    node's input, a group for the calls over aggregates
    """

    calls: tuple[tuple[Expr, Formula], ...]
