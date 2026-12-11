from __future__ import annotations

from dataclasses import dataclass

from pglast import ast

from sqlforge.inference.catalog import Table, View


@dataclass(frozen=True, slots=True)
class DerivedTable:
    scope: Scope
    lateral: bool


@dataclass(frozen=True, slots=True)
class Cte:
    scope: Scope


@dataclass(frozen=True, slots=True)
class UsingJoin:
    aliases: tuple[ast.Node, ...]


type Source = Table | View | DerivedTable | Cte | UsingJoin


@dataclass(frozen=True, slots=True)
class FromItem:
    name: str
    colnames: tuple[str, ...]
    source: Source


@dataclass(slots=True, eq=False)
class Scope:
    stmt: ast.SelectStmt
    from_items: list[FromItem]  # FROM item n is from_items[n - 1]
    subquery_scopes: list[Scope]
    set_operation_scopes: list[Scope]
    is_correlated_subquery: bool = False

    @property
    def colnames(self) -> tuple[str, ...]:
        if self.set_operation_scopes:
            return self.set_operation_scopes[0].colnames

        return tuple(t.name for t in self.stmt.targetList or ())

    @property
    def outputs(self) -> tuple[ast.Node, ...]:
        return tuple(t.val for t in self.stmt.targetList or ())

    @classmethod
    def empty(cls, stmt: ast.SelectStmt) -> Scope:
        return cls(stmt, [], [], [])

    @classmethod
    def setop(cls, stmt: ast.SelectStmt, left: Scope, right: Scope) -> Scope:
        correlated = left.is_correlated_subquery or right.is_correlated_subquery
        return cls(stmt, [], [], [left, right], correlated)


@dataclass(frozen=True, slots=True)
class Attr:
    """
    a Var before the level it is read from is known.
    """

    varno: int
    attno: int

    def node(self, levelsup: int) -> ast.Var:
        return ast.Var(varno=self.varno, varattno=self.attno, varlevelsup=levelsup)


@dataclass(frozen=True, slots=True)
class WithQuery:
    scope: Scope
    colnames: tuple[str, ...]


type Ctes = tuple[dict[str, WithQuery], ...]
