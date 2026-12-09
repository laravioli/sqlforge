from __future__ import annotations

from dataclasses import dataclass

from pglast import ast

from .catalog import Catalog


@dataclass(eq=False)
class Scope:
    pass


def build_scope(stmt: ast.SelectStmt, catalog: Catalog) -> Scope:
    return Scope()
