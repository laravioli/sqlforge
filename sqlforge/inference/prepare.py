from __future__ import annotations

from collections.abc import Callable

from pglast import ast, parse_sql
from pglast.enums import GroupingSetKind

from sqlforge.introspection.catalog import View
from sqlforge.structures import TransformedSQL

from .catalog import Catalog
from .evaluation.syntax import walk
from .exception import ByPassed
from .scope import Scope, build_scope


def contain_dml(node: ast.Node) -> bool:
    return isinstance(
        node, (ast.InsertStmt, ast.UpdateStmt, ast.DeleteStmt, ast.MergeStmt)
    )


def is_recursive(node: ast.Node) -> bool:
    """WITH RECURSIVE isn't analyzed yet"""
    return isinstance(node, ast.WithClause) and bool(node.recursive)


def has_grouping_sets(node: ast.Node) -> bool:
    """ROLLUP, CUBE, GROUPING SETS; GROUP BY () is one plain group"""
    return (
        isinstance(node, ast.GroupingSet)
        and node.kind is not GroupingSetKind.GROUPING_SET_EMPTY
    )


BYPASS: list[Callable[[ast.Node], bool]] = [
    contain_dml,
    is_recursive,
    has_grouping_sets,
]


def bypass(stmt: ast.Node) -> bool:
    return any(fn(node) for node in walk(stmt) for fn in BYPASS)


def _prepare(text: str, catalog: Catalog) -> Scope:
    """the one statement of text, as PostgreSQL's parser reads it, bound"""
    match parse_sql(text)[0].stmt:
        case ast.SelectStmt() as stmt if not bypass(stmt):
            return build_scope(stmt, catalog)
        case _:  # not a query, or a node a BYPASS rule holds for
            raise ByPassed("The analyzer does not support this statement yet")


def prepare_sql(sql: TransformedSQL, catalog: Catalog) -> Scope:
    return _prepare(sql.text, catalog)  # the text PostgreSQL prepared


def prepare_view(view: View, catalog: Catalog) -> Scope:
    return _prepare(view.query, catalog)  # pg_get_viewdef's text
