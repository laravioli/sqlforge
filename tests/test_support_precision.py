"""Specific: the precision file's comparison and update, the random seed, in pytest sessions of their own
(pytester, with this suite's conftest and support; no SQL)."""

from __future__ import annotations

import json
import re
import shutil
import subprocess
from pathlib import Path

import pytest

import sqlforge

TESTS = Path(__file__).resolve().parent


@pytest.fixture
def inner(pytester: pytest.Pytester) -> pytest.Pytester:
    """a session with this suite's conftest and support, its precision tests made up"""
    pytester.makeconftest((TESTS / "conftest.py").read_text())
    shutil.copytree(TESTS / "support", pytester.path / "support")
    return pytester


def queries(pytester: pytest.Pytester, claims: dict[str, str]) -> None:
    """one precision test per query, test_q[<name>], recording the claims given"""
    pytester.makepyfile(
        test_q=f"""
import pytest

CLAIMS = {claims!r}


@pytest.mark.parametrize("name", list(CLAIMS))
def test_q(name, record_property):
    record_property("precision", "perfect")
    record_property("claims", CLAIMS[name])
"""
    )


def run(pytester: pytest.Pytester, *args: str) -> tuple[int, str]:
    result = pytester.runpytest_subprocess("-p", "no:cacheprovider", *args)
    return int(result.ret), result.stdout.str()


def recorded(pytester: pytest.Pytester) -> dict[str, str]:
    data = json.loads((pytester.path / "precision" / "pg18.json").read_text())
    return data["claims"]


def q(name: str) -> str:
    return f"test_q.py::test_q[{name}]"


def test_record_compare_update(inner: pytest.Pytester) -> None:
    queries(inner, {"q1": "NN", "q2": "⊤", "q3": "NN"})
    code, out = run(inner)
    assert code == 0 and "3 new, 0 dropped, out of 3" in out
    assert not (inner.path / "precision").exists()

    code, out = run(inner, "--precision-update")
    assert code == 0 and "pg18.json updated: 3 queries" in out
    assert recorded(inner) == {q("q1"): "NN", q("q2"): "⊤", q("q3"): "NN"}
    code, out = run(inner)
    assert code == 0 and "0 less precise, 0 more precise, 0 new, 0 dropped" in out

    # q1 loses, q2 gains, q3 is gone, q4 is new
    queries(inner, {"q1": "⊤", "q2": "NN", "q4": "NN"})
    code, out = run(inner)
    # a loss is a signal, not a fail
    assert code == 0
    assert "1 less precise, 1 more precise, 1 new, 1 dropped (a signal" in out
    assert "  less precise  q1: NN → ⊤" in out
    assert "  more precise  q2: ⊤ → NN" in out
    assert "  dropped       q3: NN → gone" in out

    # q2 deselected keeps its entry; q3, gone from a collected file, drops out
    code, _ = run(inner, "--precision-update", "-k", "q1 or q4")
    assert code == 0
    assert recorded(inner) == {q("q1"): "⊤", q("q2"): "⊤", q("q4"): "NN"}


def test_the_file_names_the_commit_it_ran_on(inner: pytest.Pytester) -> None:
    queries(inner, {"q1": "NN"})
    run(inner, "--precision-update")
    data = json.loads((inner.path / "precision" / "pg18.json").read_text())
    root = Path(sqlforge.__file__).resolve().parents[1]
    head = subprocess.run(
        ["git", "rev-parse", "--short", "HEAD"],
        cwd=root,
        capture_output=True,
        text=True,
        check=True,
    ).stdout.strip()
    assert list(data) == ["run on", "claims"] and data["run on"].startswith(head)


def test_an_errored_run_records_nothing(inner: pytest.Pytester) -> None:
    queries(inner, {"q1": "NN"})
    run(inner, "--precision-update")
    queries(inner, {"q1": "⊤"})
    inner.makepyfile(
        test_broken="""
import pytest


@pytest.fixture
def broken():
    raise RuntimeError("setup")


def test_broken(broken):
    pass
"""
    )
    code, out = run(inner, "--precision-update")
    assert code == 1 and "not recorded: the run stopped or 1 tests errored" in out
    assert recorded(inner) == {q("q1"): "NN"}


def test_random_seed(inner: pytest.Pytester) -> None:
    """--seed random: a new seed at each run, shown, and shown again when given back"""
    queries(inner, {"q1": "NN"})
    outs = [run(inner, "-q", "--seed", "random")[1] for _ in range(2)]
    first, second = (re.findall(r"--seed (\d+) --fuzz 25", out) for out in outs)
    assert len(first) == len(second) == 1 and first != second
    assert not any("compared with the last run" in out for out in outs)
    assert (
        f"--seed {first[0]} --fuzz 7"
        in run(inner, "--seed", first[0], "--fuzz", "7")[1]
    )
    # the default seed, the same queries at each run: nothing to show
    out = run(inner)[1]
    assert "--seed" not in out and "compared with the last run" in out
