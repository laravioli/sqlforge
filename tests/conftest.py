"""Options, the Suite, the throwaway database, the comparison with the last run, the
precision report and its file."""

from __future__ import annotations

import json
import os
import re
import secrets
import subprocess
import time
from collections import Counter
from collections.abc import Iterator
from pathlib import Path

import pytest
from support.claims import KINDS, PERFECT, UNSOUND, compare
from support.corpus import Query
from support.suite import Suite

# PostgreSQL 18 with the sqlforge_tree extension, built from pgext/Dockerfile
IMAGE = "sqlforge-postgres:18"
LABEL = "owner=sqlforge-tests"
# the pytest process a container belongs to: a run removes the containers of runs gone only
RUN = "sqlforge-tests.pid"

# test_support_precision.py runs pytest sessions of its own
pytest_plugins = ("pytester",)

LAST_RUNS = Path(__file__).resolve().parents[1] / ".pytest_cache" / "sqlforge_last_runs"
# the precision tests' claims, kept with each commit: pg<major>.json (README.md)
PRECISION = Path(__file__).resolve().parent / "precision"
_server: dict[str, int] = {}


def _seed(value: str) -> int:
    """--seed: a number, or random for a new one at each run"""
    return 1 + secrets.randbelow(10**9) if value == "random" else int(value)


def pytest_addoption(parser: pytest.Parser) -> None:
    g = parser.getgroup("sqlforge")
    g.addoption(
        "--dsn",
        default=os.environ.get("SQLFORGE_TEST_DSN"),
        help="a database of its own, named sqlforge_tests: the tests drop and recreate its "
        "schemas (default: $SQLFORGE_TEST_DSN, else a throwaway container, see --image)",
    )
    g.addoption(
        "--image",
        default=IMAGE,
        help=f"the throwaway container's image (default {IMAGE}, built by "
        f"docker build --pull -t {IMAGE} pgext)",
    )
    g.addoption(
        "--datasets",
        type=int,
        default=6,
        help="random data sets every query runs on (default 6)",
    )
    g.addoption(
        "--seed",
        type=_seed,
        default=0,
        help="seed of the data sets and of the generated queries (default 0), or random: "
        "a new one, shown at the end of the run",
    )
    g.addoption(
        "--fuzz",
        type=int,
        default=25,
        help="random queries per generator (default 25)",
    )
    g.addoption(
        "--precision-update",
        action="store_true",
        help="record this run's claims in tests/precision/pg<major>.json, the losses too "
        "(make precision, README.md)",
    )


FUNCTION_MODULES = {"test_functions.py"}
FUNCTION_GENERATORS = {
    "functions",
    "function_calls",
    "function_calls_udf",
    "function_calls_shadow",
    "function_calls_shadow_first",
}
_function_ids: set[str] = set()


def pytest_configure(config: pytest.Config) -> None:
    config.addinivalue_line(
        "markers", "functions: needs knowledge of functions (README.md)"
    )


def _in_functions_group(item: pytest.Item) -> bool:
    callspec = getattr(item, "callspec", None)
    params = callspec.params if callspec is not None else {}
    if item.path.name in FUNCTION_MODULES:
        return True
    if item.path.name == "test_generators.py":
        return params.get("name") in FUNCTION_GENERATORS
    query = params.get("query")
    return isinstance(query, Query) and query.functions


def pytest_collection_modifyitems(items: list[pytest.Item]) -> None:
    for item in items:
        if _in_functions_group(item):
            item.add_marker(pytest.mark.functions)
            _function_ids.add(item.nodeid)


# the tests this run selected, and those -k or -m deselected: --precision-update rewrites
# the entries of the first, keeps the second's
_selected: set[str] = set()
_deselected: set[str] = set()


def pytest_deselected(items: list[pytest.Item]) -> None:
    _deselected.update(item.nodeid for item in items)


def pytest_collection_finish(session: pytest.Session) -> None:
    _selected.update(item.nodeid for item in session.items)


@pytest.fixture(scope="session")
def suite(request: pytest.FixtureRequest) -> Iterator[Suite]:
    dsn = request.config.getoption("dsn") or _container(request)
    # argparse's namespace: getoption types every option as maybe None
    options = request.config.option
    s = Suite(dsn, options.datasets, options.seed)
    _server["major"] = max(
        (int(f[2:]) for f in s.features if f.startswith("pg")), default=16
    )
    yield s
    s.db.close()


@pytest.fixture(scope="session")
def fuzz_count(request: pytest.FixtureRequest) -> int:
    return request.config.option.fuzz


def _docker(*args: str, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["docker", *args], check=check, capture_output=True, text=True
    )


def container_name(image: str) -> str:
    """sqlforge-tests-pg18-<pid> for postgres:18: each run has a container of its own"""
    tag = image.rsplit(":", 1)[1] if ":" in image else "latest"
    return f"sqlforge-tests-pg{re.sub(r'[^A-Za-z0-9_.-]', '-', tag)}-{os.getpid()}"


def _container(request: pytest.FixtureRequest) -> str:
    image: str = request.config.option.image
    # docker would look for it on Docker Hub: the extension's image is built here
    if _docker("image", "inspect", image, check=False).returncode:
        pytest.exit(f"no image {image}: docker build --pull -t {IMAGE} pgext", 2)
    name = container_name(image)
    # a crashed run leaves its container: remove it once its pytest is gone, but never a
    # live run's (removing that one made every test of the other run error)
    listed = _docker(
        "ps", "-a", "--filter", f"label={LABEL}",
        "--format", f'{{{{.ID}}}} {{{{.Label "{RUN}"}}}}', check=False,
    )  # fmt: skip
    for line in listed.stdout.splitlines():
        cid, _, pid = line.partition(" ")
        if not pid.isdigit():
            continue  # an older harness's container: its run can't be told alive
        try:
            os.kill(int(pid), 0)  # signal 0 checks the process, sends nothing
        except ProcessLookupError:
            _docker("rm", "-f", cid, check=False)
        except PermissionError:
            continue  # alive, another user's
    # a free host port, chosen by docker: runs side by side never share one
    _docker(
        "run", "-d", "--name", name, "--label", LABEL, "--label", f"{RUN}={os.getpid()}",
        "-e", "POSTGRES_HOST_AUTH_METHOD=trust", "-e", "POSTGRES_DB=sqlforge_tests",
        "-p", "127.0.0.1::5432", "--tmpfs", "/var/lib/postgresql",
        "--memory", "1g", image,
        # its ANALYZE of a parent table deadlocks with a TRUNCATE (data.clear), which
        # locks the child first
        "-c", "autovacuum=off",
    )  # fmt: skip
    request.addfinalizer(lambda: _docker("rm", "-f", name, check=False))
    # 127.0.0.1:<port>
    port = _docker("port", name, "5432/tcp").stdout.split()[0].rsplit(":", 1)[1]
    deadline = time.monotonic() + 60
    # over TCP: the image's first-start server only listens on a socket
    ready = ("exec", name, "pg_isready", "-h", "127.0.0.1", "-U", "postgres")
    while _docker(*ready, check=False).returncode:
        if time.monotonic() > deadline:
            pytest.fail(f"{name} not ready after 60 s")
        time.sleep(0.5)
    return f"postgresql://postgres@127.0.0.1:{port}/sqlforge_tests"


_outcomes: dict[str, str] = {}
# each precision test's verdict (claims.KINDS, PERFECT or UNSOUND) and claims
_precision: dict[str, tuple[str, str]] = {}
# each expectation checked on data, what it allows that no run showed, and the number
# of outcomes it declares no run can show
_unwitnessed: dict[str, list[str]] = {}
_unwitnessable: dict[str, int] = {}
# a test that errored judged nothing: --precision-update must not drop its entry
_errors: set[str] = set()


def pytest_runtest_logreport(report: pytest.TestReport) -> None:
    if report.when == "call" or report.outcome != "passed":
        xfailed = hasattr(report, "wasxfail") and report.skipped
        _outcomes[report.nodeid] = "xfailed" if xfailed else report.outcome
    if report.when != "call" and report.outcome == "failed":
        _errors.add(report.nodeid)
    # the properties a precision test records (record_property), before its assert
    recorded = dict(report.user_properties)
    if report.when == "call" and "precision" in recorded:
        _precision[report.nodeid] = (
            str(recorded["precision"]),
            str(recorded["claims"]),
        )
    # test_expect.py's: the outcomes an expectation allows that no run showed, and those
    # it declares no run can show
    unshown = recorded.get("unwitnessed")
    if report.when == "call" and isinstance(unshown, list):
        _unwitnessed[report.nodeid] = [str(item) for item in unshown]
        _unwitnessable[report.nodeid] = int(str(recorded.get("unwitnessable", 0)))


# the run's claims against those of the precision file, by change (claims.compare, "new",
# or "dropped": an entry --precision-update removes): (node id, recorded, now) each; and
# what --precision-update did
_changes: dict[str, list[tuple[str, str, str]]] = {}
CHANGES = ("less precise", "more precise", "new", "dropped")
_notes: list[str] = []
# the commit the file says its claims were measured on, and whether this run wrote it
_recorded_on: list[str] = []
_written: list[str] = []


def _precision_file() -> Path:
    return PRECISION / f"pg{_server.get('major', 18)}.json"


def _git(*args: str) -> str:
    """git's answer in the repository of the sqlforge under test"""
    import sqlforge

    root = Path(sqlforge.__file__).resolve().parents[1]
    out = subprocess.run(
        ["git", *args], cwd=root, capture_output=True, text=True, check=False
    )
    return out.stdout.strip()


def _run_on() -> str:
    """the commit this run is on, and whether the code differs from it: a file can't name
    the commit that holds it, so it names its parent and the changes the commit adds"""
    head = _git("rev-parse", "--short", "HEAD") or "unknown"
    code = ("sqlforge", "tests", ":!tests/precision")
    changed = _git("status", "--porcelain", "--", *code)
    return f"{head} with uncommitted changes" if changed else head


def pytest_sessionfinish(session: pytest.Session, exitstatus: int) -> None:
    if not _precision:
        return
    file = _precision_file()
    # {"run on": the commit, "claims": {node id: claims}} (README.md, "Precision")
    data = json.loads(file.read_text()) if file.exists() else {}
    recorded: dict[str, str] = data.get("claims", {})
    _recorded_on.append(data.get("run on", ""))
    for nodeid, (_, claims) in sorted(_precision.items()):
        old = recorded.get(nodeid)
        change = "new" if old is None else compare(claims, old)
        if change != "same":
            _changes.setdefault(change, []).append((nodeid, old or "", claims))
    # an entry stays when its test was deselected (-k, -m) or its file not collected; one
    # whose test judged nothing (now skipped, bypassed) or is gone from a collected file
    # drops out
    files = {nodeid.split("::")[0] for nodeid in _selected | _deselected}

    def kept(nodeid: str) -> bool:
        if nodeid in _deselected:
            return True
        return nodeid not in _selected and nodeid.split("::")[0] not in files

    for nodeid in sorted(recorded.keys() - _precision.keys()):
        if not kept(nodeid):
            _changes.setdefault("dropped", []).append((nodeid, recorded[nodeid], ""))
    # precision lost is a signal, not a fail (the user, 2026-12-17): listed, the run's
    # outcome unchanged
    if not session.config.option.precision_update:
        return
    # an interrupted run or an errored test judged less than it selected
    if exitstatus not in (pytest.ExitCode.OK, pytest.ExitCode.TESTS_FAILED) or _errors:
        _notes.append(f"not recorded: the run stopped or {len(_errors)} tests errored")
        return
    claims = {nodeid: c for nodeid, c in recorded.items() if kept(nodeid)}
    claims |= {nodeid: c for nodeid, (_, c) in _precision.items()}
    run_on = _run_on()
    # the commit first, then one line per query, sorted: a commit's diff shows each claim
    data = {"run on": run_on, "claims": dict(sorted(claims.items()))}
    PRECISION.mkdir(exist_ok=True)
    file.write_text(json.dumps(data, indent=0, ensure_ascii=False) + "\n")
    _written.append(file.name)
    _notes.append(f"{file.name} updated: {len(claims)} queries, run on {run_on}")


def _branch() -> str:
    return _git("branch", "--show-current") or "detached"


def _precision_table(w: pytest.TerminalReporter) -> None:
    """the verdicts by group, a column each: judged, perfect and their share, each gap's
    kind, unsound"""
    groups = {
        group: Counter(
            kind
            for nodeid, (kind, _) in _precision.items()
            if (nodeid in _function_ids) == (group == "functions")
        )
        for group in ("core", "functions")
    }
    groups["all"] = groups["core"] + groups["functions"]
    rows = [
        ("judged", [str(c.total()) for c in groups.values()]),
        ("perfect", [str(c[PERFECT]) for c in groups.values()]),
        (
            "precision",
            [
                f"{100 * c[PERFECT] / c.total():.1f}%" if c else "-"
                for c in groups.values()
            ],
        ),
        ("gaps", [""] * len(groups)),
        *((f"  {kind}", [str(c[kind]) for c in groups.values()]) for kind in KINDS),
        ("unsound", [str(c[UNSOUND]) for c in groups.values()]),
    ]
    w.section("precision by group")
    w.line(f"{'':<22}" + "".join(f"{group:>11}" for group in groups))
    for label, values in rows:
        line = f"{label:<22}" + "".join(f"{value:>11}" for value in values)
        w.line(line.rstrip())


def _query(nodeid: str) -> str:
    """a precision test's query, its id between brackets: app/alice/chess::friends"""
    return nodeid.partition("[")[2].removesuffix("]") or nodeid


def _precision_against_file(w: pytest.TerminalReporter) -> None:
    """what changed since the precision file was written, one line per query:
    less precise  app/alice/chess::profile: NN ⊤ → ⊤ ⊤"""
    w.section(f"precision against tests/precision/{_precision_file().name}")
    run_on = _recorded_on[0]
    w.line(f"its claims were run on {run_on}" if run_on else "no claims recorded yet")
    counts = ", ".join(f"{len(_changes.get(c, []))} {c}" for c in CHANGES)
    # a loss is a signal: fixed, or recorded (make precision) and explained
    lost = " (a signal: fix it, or record it with make precision)"
    lost = lost if _changes.get("less precise") and not _written else ""
    w.line(f"{counts}{lost}, out of {len(_precision)} queries judged")
    # the queries whose claims changed or dropped out; a new one is only counted
    for change in ("less precise", "more precise", "dropped"):
        rows = _changes.get(change, [])
        for nodeid, old, new in rows[:30]:
            w.line(f"  {change:<13} {_query(nodeid)}: {old} → {new or 'gone'}")
        if len(rows) > 30:
            w.line(f"  ... and {len(rows) - 30} more {change}")
    for line in _notes or ["make precision records this run's claims"]:
        w.line(line)


def _witness_report(w: pytest.TerminalReporter) -> None:
    """the expectations that allow an outcome no run showed, by kind, then each:
    app/alice/chess::game_state: column 2: ⊤ without a NULL"""
    w.section("expectations without a witness")
    loose = {nodeid: items for nodeid, items in _unwitnessed.items() if items}
    w.line(
        f"{len(loose)} of {len(_unwitnessed)} expectations allow an outcome no run "
        "showed (a loose expectation, or data that never reach the case)"
    )
    declared = sum(_unwitnessable.values())
    w.line(
        f"{declared} outcomes declared unwitnessable (-- unwitnessable:, README.md), in "
        f"{sum(1 for n in _unwitnessable.values() if n)} expectations"
    )
    # "column 2: ⊤ without a NULL" counts as "⊤ without a NULL"
    kinds = Counter(
        item.split(": ", 1)[1] for items in loose.values() for item in items
    )
    for kind, n in sorted(kinds.items()):
        w.line(f"  {kind}: {n}")
    for nodeid, items in sorted(loose.items())[:30]:
        w.line(f"  {_query(nodeid)}: {'; '.join(items)}")
    if len(loose) > 30:
        w.line(f"  ... and {len(loose) - 30} more (the JUnit report's properties)")


def pytest_terminal_summary(
    terminalreporter: pytest.TerminalReporter, config: pytest.Config
) -> None:
    if not _outcomes:
        return
    w = terminalreporter
    _group_report(w)
    # another seed draws other queries on other rows: shown to run them again, and kept
    # out of the last run's file, which compares the same queries
    options = config.option
    if options.seed:
        w.section("seed")
        w.line(f"the same queries again: --seed {options.seed} --fuzz {options.fuzz}")
    else:
        _compare_with_last_run(w)


def _group_report(w: pytest.TerminalReporter) -> None:
    w.section("failures by group")
    for group in ("core", "functions"):
        ids = [k for k in _outcomes if (k in _function_ids) == (group == "functions")]
        failed = sum(_outcomes[k] == "failed" for k in ids)
        w.line(f"{group}: {failed} failed, out of {len(ids)} tests run")
    # an imprecise claim passes its test: the precision tests' verdicts are counted here
    if _precision:
        _precision_table(w)
        _precision_against_file(w)
    if _unwitnessed:
        _witness_report(w)


def _compare_with_last_run(w: pytest.TerminalReporter) -> None:
    branch = _branch()
    major = _server.get("major", 18)
    if major != 18:
        branch = f"{branch}@pg{major}"
    LAST_RUNS.mkdir(parents=True, exist_ok=True)
    file = LAST_RUNS / f"{branch.replace('/', '__')}.json"
    last = json.loads(file.read_text()) if file.exists() else {}
    common = _outcomes.keys() & last.keys()
    broke = sorted(
        k for k in common if _outcomes[k] == "failed" and last[k] != "failed"
    )
    fixed = sorted(
        k for k in common if last[k] == "failed" and _outcomes[k] != "failed"
    )
    file.write_text(json.dumps(last | _outcomes, indent=0, sort_keys=True))

    w.section(f"compared with the last run on {branch}")
    if not last:
        w.line(f"first run on {branch}: saved as the baseline")
        return
    w.line(
        f"{len(broke)} newly failing, {len(fixed)} newly passing, out of {len(common)} "
        "tests run both times (the fuzz generators may draw other queries from run to run)"
    )
    for title, ids in (("newly failing", broke), ("newly passing", fixed)):
        for nodeid in ids[:30]:
            group = " [functions]" if nodeid in _function_ids else ""
            w.line(f"  {title}{group}: {nodeid}")
        if len(ids) > 30:
            w.line(f"  ... and {len(ids) - 30} more {title}")
