"""Each generator's queries: sound claims on the data, DML bypassed."""

from __future__ import annotations

from types import ModuleType

import pytest
from support.claims import show
from support.oracle import contradictions
from support.pipeline import generated
from support.suite import Suite

from fuzzer import (
    casts,
    composites,
    dml,
    dml_scopes,
    function_calls,
    functions,
    general,
    notebook,
    predicates,
    row_merges,
    rules,
    rv_rows,
    rv_types,
    shop_scopes,
    shop_users,
    stored,
    trees,
)

GENERATORS: dict[str, tuple[ModuleType, str]] = {  # name -> (module, function)
    "general": (general, "generate"),
    "general_casts": (general, "generate_casts"),
    "notebook": (notebook, "generate"),
    "functions": (functions, "generate"),
    "predicates": (predicates, "generate"),
    "casts": (casts, "generate"),
    "stored": (stored, "generate"),
    "composites": (composites, "generate"),
    "rv_rows": (rv_rows, "generate"),
    "rv_types": (rv_types, "generate"),
    "row_merges": (row_merges, "generate"),
    "shop_scopes": (shop_scopes, "generate"),
    "shop_users": (shop_users, "generate"),
    "rules": (rules, "generate"),
    "trees": (trees, "generate"),
    "trees_arrays": (trees, "generate_arrays"),
    "trees_rows": (trees, "generate_rows"),
    "function_calls": (function_calls, "generate"),
    "function_calls_udf": (function_calls, "generate_udf"),
    "function_calls_shadow": (function_calls, "generate_shadow"),
    "function_calls_shadow_first": (function_calls, "generate_shadow_first"),
    "dml": (dml, "generate"),
    "dml_select": (dml, "generate_select"),
    "dml_scopes": (dml_scopes, "generate"),
}


def queries(suite: Suite, module: ModuleType, fn: str, n: int) -> list[str]:
    make = getattr(module, fn)
    if getattr(module, "NEEDS_DB", False):
        return make(suite.seed, n, suite.db)
    return make(suite.seed, n)


@pytest.mark.parametrize("name", GENERATORS)
def test_generator(name: str, suite: Suite, fuzz_count: int) -> None:
    module, fn = GENERATORS[name]
    path = tuple(getattr(module, "PATHS", {}).get(fn, getattr(module, "PATH", ())))
    texts = {
        f"fuzz/{name}::{i}": q
        for i, q in enumerate(queries(suite, module, fn, fuzz_count))
    }
    # through sqlforge's rewrite, as a user's query: what PostgreSQL prepares
    rewritten = {sid: generated("fuzz", q) for sid, q in texts.items()}
    runs = suite.run({sid: (sql, path) for sid, sql in rewritten.items()})
    kept = [sid for sid, run in runs.items() if run.status != "pg-error"]
    # some grammars write many queries PostgreSQL refuses
    assert len(kept) * 10 >= len(texts), (
        f"PostgreSQL rejects {len(texts) - len(kept)} of {len(texts)} queries: the "
        "generator is out of step with the test database, e.g. "
        f"{next(r.pg_error for r in runs.values() if r.pg_error)}"
    )
    problems = []
    dml_only = getattr(module, "DML", False) and fn == "generate"
    for sid in kept:
        run = runs[sid]
        if run.status == "crash":
            problems.append(
                f"{sid}: the engine failed: {run.error}\n      {texts[sid]}"
            )
        elif dml_only and run.status not in ("bypassed", "unsupported"):
            claims = show(run.claims)
            problems.append(
                f"{sid}: DML analysed ({run.status}): {claims}\n      {texts[sid]}"
            )
    if not dml_only:
        seen = suite.observe({sid: (rewritten[sid].text, path, None) for sid in kept})
        for sid in kept:
            if runs[sid].status == "ok":
                claims = show(runs[sid].claims)
                for line in contradictions(runs[sid].claims, seen[sid]):
                    problems.append(
                        f"{sid}: {line} (claims {claims})\n      {texts[sid]}"
                    )
    assert not problems, (
        f"{len(problems)} problems in {len(kept)} queries:\n" + "\n".join(problems[:12])
    )
