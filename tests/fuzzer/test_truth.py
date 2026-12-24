"""Generated truth tables: the claims must allow PostgreSQL's outcome."""

from __future__ import annotations

from support.corpus import CATALOG, statements
from support.pipeline import Run, generated
from support.suite import Suite

from fuzzer import truth

WHERE = {"true": "{p}", "false": "NOT ({p})", "null": "({p}) IS NULL"}
OUTCOME = {True: "true", False: "false", None: "null"}


def postgres(suite: Suite, p: str, path: tuple[str, ...]) -> object:
    """PostgreSQL's value of P, or 'error: <message>'"""
    try:
        suite.db.execute(f"SET search_path = {', '.join(path)}")
        return suite.db.fetchval(f"SELECT ({p})")
    except Exception as e:  # noqa: BLE001
        return "error: " + str(e).splitlines()[0]
    finally:
        suite.db.execute(statements(CATALOG)["reset_search_path"])


def where_problems(runs: dict[str, Run], cid: str, value: bool | None) -> list[str]:
    """the engine must not call the query of PostgreSQL's outcome empty"""
    out = []
    for o in WHERE:
        run = runs[f"{cid}#{o}"]
        if run.status == "crash":
            out.append(f"the engine failed on the {o} query: {run.error}")
        elif o == OUTCOME[value] and run.status == "ok" and run.claims[0].null == "⊥":
            out.append(f"PostgreSQL says {o}, the engine says that query has no row")
    return out


def _generated(
    suite: Suite, family: str, conditions: list[str], form: str
) -> list[str]:
    """every unsound outcome of a list of generated conditions, as readable lines"""
    ids = {f"truth/{family}::{i}": p for i, p in enumerate(conditions)}
    path = truth.PATH
    if form == "case":
        texts = {
            cid: f"SELECT CASE WHEN {p} THEN 1 END, CASE WHEN NOT ({p}) THEN 1 END, ({p})"
            for cid, p in ids.items()
        }
    else:
        texts = {
            f"{cid}#{o}": f"SELECT 1 AS c WHERE {w.format(p=p)}"
            for cid, p in ids.items()
            for o, w in WHERE.items()
        }
    runs = suite.run({sid: (generated("truth", q), path) for sid, q in texts.items()})
    out = []
    for cid, p in ids.items():
        value = postgres(suite, p, path)
        # a truth value; an error ("error: ...") checks nothing
        if not (value is None or isinstance(value, bool)):
            continue
        if form == "where":
            lines = where_problems(runs, cid, value)
        else:
            lines = truth.case_problems(runs[cid], value)
        out += [f"{p}\n      {line}" for line in lines]
    return out


def test_in_any_all(suite: Suite) -> None:
    problems = _generated(suite, "in_any_all", list(truth.in_any_all()), "case")
    assert not problems, f"{len(problems)} unsound:\n" + "\n".join(problems[:30])


def test_coerced_fields(suite: Suite, fuzz_count: int) -> None:
    conditions = truth.coerced(suite.seed, fuzz_count * 8)
    problems = _generated(suite, "coerced", conditions, "where")
    assert not problems, f"{len(problems)} unsound:\n" + "\n".join(problems[:30])


def test_constant_conditions(suite: Suite, fuzz_count: int) -> None:
    conditions = truth.constant(suite.seed, fuzz_count * 8)
    problems = _generated(suite, "constant", conditions, "where")
    assert not problems, f"{len(problems)} unsound:\n" + "\n".join(problems[:30])
