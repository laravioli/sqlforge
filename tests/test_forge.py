"""Specific: the pipeline as the sqlforge command runs it (specific/forge.sql)."""

from __future__ import annotations

import asyncio
from pathlib import Path

import pytest
from support.corpus import FIXTURES
from support.pipeline import dsn_with
from support.suite import Suite

from sqlforge.config import Config
from sqlforge.forge import Blacksmith
from sqlforge.loader import load_sql

SOURCE = FIXTURES / "specific" / "forge.sql"


def _generated(dsn: str, tmp_path: Path) -> str:
    cfg = Config(sources=[SOURCE], out=tmp_path / "out", dsn=dsn)
    outputs = asyncio.run(Blacksmith.forge(cfg, load_sql(cfg)))
    # forge.py: the module of forge.sql
    return next(str(o.content) for o in outputs if o.out == Path("forge.py"))


@pytest.mark.parametrize(
    "path,row",
    [
        ((), "tuple[str, public.EmailT | None]"),
        (("app", "public"), "tuple[str | None, str]"),
    ],
)
def test_search_path_of_the_connection(
    suite: Suite, tmp_path: Path, path: tuple[str, ...], row: str
) -> None:
    code = _generated(dsn_with(suite.dsn, path), tmp_path)
    assert f"-> list[{row}]:" in code, code
