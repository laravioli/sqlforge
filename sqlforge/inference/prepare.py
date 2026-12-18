from __future__ import annotations

from collections.abc import Callable

from sqlforge.tree import decode
from sqlforge.tree.enums import CmdType, GroupingSetKind
from sqlforge.tree.nodefuncs import walk
from sqlforge.tree.nodes import GroupingSet, Node, Query

from .exception import ByPassed


def contain_dml(node: Node) -> bool:
    """an INSERT, UPDATE, DELETE or MERGE, the statement or a WITH query"""
    # rewritten tree: we will handle this in a second time
    return isinstance(node, Query) and node.commandType != CmdType.CMD_SELECT


def is_recursive(node: Node) -> bool:
    """WITH RECURSIVE isn't analyzed yet"""
    return isinstance(node, Query) and node.hasRecursive


def has_grouping_sets(node: Node) -> bool:
    """ROLLUP, CUBE, GROUPING SETS; GROUP BY () is one plain group"""
    return (
        isinstance(node, GroupingSet)
        and node.kind is not GroupingSetKind.GROUPING_SET_EMPTY
    )


BYPASS: list[Callable[[Node], bool]] = [
    contain_dml,
    is_recursive,
    has_grouping_sets,
]


def prepare(tree: str | None) -> Query:
    if tree is None:
        raise ByPassed("The analyzer only analyzes queries")

    query = decode(tree)
    if any(fn(node) for node in walk(query) for fn in BYPASS):
        raise ByPassed("The analyzer does not support this statement yet")
    return query
