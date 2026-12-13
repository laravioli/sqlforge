"""Built-in functions on edge values: the claims must allow PostgreSQL's."""

from __future__ import annotations

import random
from pathlib import Path

import pytest
from support.corpus import statements
from support.db import Db
from support.pipeline import Run, generated
from support.suite import Suite

from fuzzer import values
from fuzzer.function_calls import COMMON

SAMPLES = 8


def overloads(db: Db) -> dict[str, list[tuple[str, list[str]]]]:
    read = statements(Path(__file__).with_name("catalog.sql"))["overloads"]
    out: dict[str, list[tuple[str, list[str]]]] = {}
    for name, kind, args in db.fetch(read, sorted(COMMON)):
        supported = args and all(values.supported(t) for t in args)
        if supported and (kind == "f" or len(args) == 1):
            out.setdefault(name, []).append((kind, list(args)))
    return out


def calls(
    name: str, forms: list[tuple[str, list[str]]], rng: random.Random
) -> list[str]:
    out = []
    for _ in range(SAMPLES):
        kind, declared = rng.choice(forms)
        types = values.instantiate(rng, declared)
        args = [
            values.null(t) if rng.random() < 0.3 else values.value(rng, t)
            for t in types
        ]
        if kind == "f":
            out.append(f"SELECT {name}({', '.join(args)})")
        else:
            rows = ", ".join(f"({a})" for a in args[:1] * rng.choice([0, 1, 2]))
            src = (
                f"(VALUES {rows}) AS v(x)"
                if rows
                else f"(SELECT {values.null(types[0])} AS x WHERE false) AS v"
            )
            out.append(f"SELECT {name}(v.x) FROM {src}")
    return out


Probes = tuple[dict[str, list[str]], dict[str, Run], dict[str, object]]


@pytest.fixture(scope="module")
def probes(suite: Suite) -> Probes:
    rng = random.Random(f"functions:{suite.seed}")
    by_name = {
        n: calls(n, forms, rng) for n, forms in sorted(overloads(suite.db).items())
    }
    todo = {f"fn/{n}::{i}": q for n, qs in by_name.items() for i, q in enumerate(qs)}
    runs = suite.run({sid: (generated("fn", q), ()) for sid, q in todo.items()})
    results: dict[str, object] = {}
    for sid, q in todo.items():
        try:
            results[sid] = suite.db.fetchval(q)
        except Exception:  # noqa: BLE001 - PostgreSQL rejects these edge values: nothing to check
            results[sid] = Exception
    return by_name, runs, results


@pytest.mark.parametrize("name", sorted(COMMON))
def test_function(name: str, probes: Probes) -> None:
    by_name, runs, results = probes
    if name not in by_name:
        pytest.skip("no overload with argument types the probes can write")
    problems = []
    for i, q in enumerate(by_name[name]):
        sid = f"fn/{name}::{i}"
        run, value = runs[sid], results[sid]
        if run.status == "crash":
            problems.append(f"the engine failed: {run.error}\n      {q}")
        if run.status != "ok" or value is Exception:
            continue
        claim = run.claims[0].null
        if value is None and claim in ("NN", "⊥"):
            problems.append(
                f"PostgreSQL returns NULL, the engine says {claim}\n      {q}"
            )
        if value is not None and claim in ("NUL", "⊥"):
            problems.append(
                f"PostgreSQL returns {value!r}, the engine says {claim}\n      {q}"
            )
    assert not problems, "\n".join(problems)
