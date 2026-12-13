"""The names generator's queries, checked on zz_names' own data sets."""

from __future__ import annotations

import pytest
from support.pipeline import Run, generated
from support.suite import Suite

from fuzzer import names

Checked = dict[str, tuple[str, Run, list[str]]]


@pytest.fixture(scope="module")
def checked(suite: Suite, fuzz_count: int) -> Checked:
    texts = {
        f"names/gen::{i}": q
        for i, q in enumerate(names.generate(suite.seed, fuzz_count * 8))
    }
    rewritten = {sid: generated("names", q) for sid, q in texts.items()}
    runs = suite.run({sid: (sql, names.PATH) for sid, sql in rewritten.items()})
    valid = {
        sid: (rewritten[sid].text, r) for sid, r in runs.items() if r.pg_error is None
    }
    unsound = names.unsound(suite, valid)
    return {sid: (texts[sid], runs[sid], unsound.get(sid, [])) for sid in texts}


def test_generated(checked: Checked) -> None:
    """the generator in step with PostgreSQL: most of its queries are valid, so that
    test_claims_sound checks something"""
    valid = [sid for sid, (_, run, _) in checked.items() if run.pg_error is None]
    errors = [run.pg_error for _, run, _ in checked.values() if run.pg_error]
    assert len(valid) * 5 >= len(checked), (
        f"PostgreSQL rejects {len(checked) - len(valid)} of {len(checked)} queries: the "
        f"generator is out of step, e.g. {errors[0] if errors else ''}"
    )


def test_claims_sound(checked: Checked) -> None:
    """the engine end to end on the same queries: no crash, no claim the data sets
    contradict (a name resolved wrong shows here too, as a column read from another table)"""
    valid = {sid: c for sid, c in checked.items() if c[1].pg_error is None}
    statuses: dict[str, int] = {}
    for _, run, _ in valid.values():
        statuses[run.status] = statuses.get(run.status, 0) + 1
    print(f"\nthe engine on {len(valid)} queries: {statuses}")
    bad = [(sql, problems) for sql, _, problems in valid.values() if problems]
    assert not bad, f"{len(bad)} of {len(valid)} queries:\n" + "\n\n".join(
        "\n".join(problems[:3]) + f"\n   {sql}" for sql, problems in bad[:5]
    )
