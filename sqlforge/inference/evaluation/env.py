from __future__ import annotations

from dataclasses import dataclass, replace
from functools import reduce
from typing import Protocol

from sqlforge.inference.catalog import Catalog
from sqlforge.inference.context import Context, Formula
from sqlforge.inference.exception import UnknownColumn
from sqlforge.inference.structures.col import CCol
from sqlforge.inference.structures.relation import Row, RtIndex, Subquery
from sqlforge.tree.nodes import Query

from .notebook import Notebook


class AnalyzerProtocol(Protocol):
    ctx: Context
    side: list[Formula]
    notebook: Notebook
    catalog: Catalog

    def subquery(self, expr: Query, env: Env) -> Subquery: ...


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

    def item(self, rtindex: RtIndex, levelsup: int) -> CCol:
        """
        the whole row of FROM item rtindex of the query levelsup queries up
        """
        if levelsup == 0:
            return self.row.items[rtindex]
        if self.outer is not None:
            return self.outer.item(rtindex, levelsup - 1)

        # a WITH query runs without the queries around it (infer.py's cte): an item of
        # an outer query is out of its reach
        raise UnknownColumn((rtindex, "*"))
