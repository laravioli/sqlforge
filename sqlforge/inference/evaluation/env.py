from __future__ import annotations

from dataclasses import dataclass, replace
from functools import reduce
from typing import Protocol

from sqlglot import exp

from sqlforge.inference.catalog import Catalog
from sqlforge.inference.context import Context, Formula
from sqlforge.inference.exception import UnknownColumn
from sqlforge.inference.structures.relation import Alias, Item, Row, Subquery

from .notebook import Notebook

type PredicateFormula = tuple[Formula, Formula]
type NullFormula = Formula


class AnalyzerProtocol(Protocol):
    ctx: Context
    side: list[Formula]
    notebook: Notebook
    catalog: Catalog

    def subquery(self, expr: exp.Select | exp.SetOperation, env: Env) -> Subquery: ...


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

    def item(self, alias: Alias) -> Item:
        """the FROM item `alias`"""
        env: Env | None = self
        while env is not None:
            if (item := env.row.items.get(alias)) is not None:
                return item
            env = env.outer
        raise UnknownColumn((alias, "*"))
