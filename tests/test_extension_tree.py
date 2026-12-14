"""Specific: the sqlforge_tree extension (pg_extension/) on specific/extension_tree.sql."""

from __future__ import annotations

import asyncpg
import pytest
from support.corpus import CATALOG, specific, statements
from support.db import TREE, Db
from support.suite import Suite

SQL = {q.name: q.text for q in specific("extension_tree")}
HARNESS = statements(CATALOG)

# how a query's text starts: its command (1 SELECT, 3 INSERT), its source (0 the statement,
# 2 a DO INSTEAD rule), and the mark of the statement's own query
OWN_QUERY = {
    "select_param": "{QUERY :commandType 1 :querySource 0 :canSetTag true ",
    "select_view": "{QUERY :commandType 1 :querySource 0 :canSetTag true ",
    "insert_defaults": "{QUERY :commandType 3 :querySource 0 :canSetTag true ",
    "insert_also": "{QUERY :commandType 3 :querySource 0 :canSetTag true ",
    "insert_instead": "{QUERY :commandType 3 :querySource 2 :canSetTag true ",
}
NO_QUERY = ("insert_nothing", "set_work_mem", "explain")


@pytest.fixture(scope="module")
def db(suite: Suite) -> Db:
    return suite.db


def printed(db: Db, sql: str) -> str:
    """the queries the prepare of sql keeps, as debug_print_rewritten prints them, its line
    breaks back to the spaces they replace (print.c's format_node_dump)"""
    dumps: list[str] = []

    def listen(_: object, message: asyncpg.PostgresLogMessage) -> None:
        if message.message == "rewritten parse tree:" and message.detail:
            dumps.append(message.detail.rstrip("\n").replace("\n", " "))

    db.conn.add_log_listener(listen)
    db.execute(HARNESS["print_rewritten"])
    try:
        db.run(db.conn.prepare(sql))
    finally:
        # before the settings go back: stop_printing's own query is printed too
        db.conn.remove_log_listener(listen)
        db.execute(HARNESS["stop_printing"])
    (dump,) = dumps
    return dump


@pytest.mark.parametrize("name", OWN_QUERY)
def test_statements_own_query(db: Db, name: str) -> None:
    """the query whose result is the statement's: the statement's own, or a DO INSTEAD
    rule's"""
    found = db.tree(SQL[name])
    assert found is not None and found.startswith(OWN_QUERY[name]), found


@pytest.mark.parametrize("name", NO_QUERY)
def test_no_query(db: Db, name: str) -> None:
    assert db.tree(SQL[name]) is None


def test_empty_text(db: Db) -> None:
    assert db.tree("") is None
    assert db.tree(" \n") is None


def test_unknown_name(db: Db) -> None:
    """a name no statement has is an error, never NULL: no tree reads as no query"""
    with pytest.raises(asyncpg.InvalidSQLStatementNameError):
        db.fetchval(TREE, "no_such_statement")


def test_the_prepares_own_analysis(db: Db) -> None:
    """the tree is the analysis the prepare kept, never made again: its table stays the
    one the prepare's search path named"""
    db.execute("SET search_path = tree_ext")
    try:
        statement = db.run(db.conn.prepare("SELECT i.id FROM item i"))
    finally:
        db.execute(HARNESS["reset_search_path"])
    item = db.fetchval("SELECT 'tree_ext.item'::regclass::oid")
    found = db.fetchval(TREE, statement.get_name())
    assert f" :relid {item} " in found, found


@pytest.mark.parametrize("name", OWN_QUERY)
def test_the_prepares_tree(db: Db, name: str) -> None:
    """the extension's text is the very query the statement's prepare keeps"""
    found = db.tree(SQL[name])
    assert found is not None and found in printed(db, SQL[name])


def test_the_prepare_keeps_no_query(db: Db) -> None:
    """what the prepare keeps of the statements that are no query: nothing after DO INSTEAD
    NOTHING, the raw statement of a utility statement"""
    assert printed(db, SQL["insert_nothing"]) == "<>"
    assert printed(db, SQL["set_work_mem"]).startswith("({QUERY :commandType 6 ")
