"""General: sqlforge's loader reads every file of fixtures/."""

from __future__ import annotations

import pytest
from support.corpus import FIXTURES, NOT_QUERIES, corpus

FILES = sorted(
    path.relative_to(FIXTURES).as_posix()
    for path in FIXTURES.rglob("*.sql")
    if path.relative_to(FIXTURES).parts[0] not in NOT_QUERIES
)


@pytest.mark.parametrize("file", FILES)
def test_file_loads(file: str) -> None:
    error = corpus().refused_files.get(file)
    assert error is None, error
