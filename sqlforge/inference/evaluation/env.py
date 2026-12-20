from __future__ import annotations

from dataclasses import dataclass, replace
from functools import reduce
from typing import Protocol

from sqlforge.inference.catalog import Catalog
from sqlforge.inference.context import Context, Formula
from sqlforge.inference.structures.datum import Datum
from sqlforge.inference.structures.relation import Relation, Row, RtIndex, Subquery
from sqlforge.tree.nodes import Query

from .notebook import Notebook


class AnalyzerProtocol(Protocol):
    ctx: Context
    side: list[Formula]
    notebook: Notebook
    catalog: Catalog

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
        return replace(self, row=row)

    def extend(self, *rows: Row) -> Env:
        return replace(
            self,
            row=reduce(Row.cross, (self.row, *rows)),
        )

    def item(self, rtindex: RtIndex, levelsup: int) -> Datum:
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
