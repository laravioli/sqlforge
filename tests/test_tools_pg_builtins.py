"""Specific: the built-ins file's generator (tools/pg_builtins.py) on small C files: each
of its rules, read by libclang as on PostgreSQL's source (no server)."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

import pytest

from tools import pg_builtins as g

# fmgr.h's call info and macros, elog.h's ereport, as PostgreSQL 18 writes them (the
# fields the rules read: isnull, args[n].isnull)
PRELUDE = """
typedef unsigned long Datum;
typedef struct NullableDatum { Datum value; _Bool isnull; } NullableDatum;
typedef struct FunctionCallInfoBaseData {
    void *flinfo;
    void *context;
    unsigned int fncollation;
    _Bool isnull;
    short nargs;
    NullableDatum args[];
} FunctionCallInfoBaseData;
typedef FunctionCallInfoBaseData *FunctionCallInfo;
typedef Datum (*PGFunction) (FunctionCallInfo fcinfo);
#define PG_FUNCTION_ARGS FunctionCallInfo fcinfo
#define PG_RETURN_NULL() do { fcinfo->isnull = 1; return (Datum) 0; } while (0)
#define PG_ARGISNULL(n) (fcinfo->args[n].isnull)
#define WARNING 19
#define ERROR 21
extern int errstart(int elevel);
extern void errfinish(void);
#define ereport(elevel, ...) do { \\
        if (errstart(elevel)) __VA_ARGS__, errfinish(); \\
        if (__builtin_constant_p(elevel) && (elevel) >= ERROR) \\
            __builtin_unreachable(); \\
    } while (0)
extern Datum undefined_helper(FunctionCallInfo fcinfo);
extern void take_flag(_Bool *flag);
typedef enum { ExprSingleResult, ExprMultipleResult, ExprEndResult } ExprDoneCond;
typedef enum {
    SFRM_ValuePerCall = 0x01, SFRM_Materialize = 0x02,
    SFRM_Materialize_Random = 0x04, SFRM_Materialize_Preferred = 0x08,
} SetFunctionReturnMode;
typedef struct ReturnSetInfo {
    int allowedModes;
    SetFunctionReturnMode returnMode;
    ExprDoneCond isDone;
} ReturnSetInfo;
typedef struct FuncCallContext { unsigned long call_cntr; } FuncCallContext;
FuncCallContext *per_MultiFuncCall(FunctionCallInfo fcinfo) {
    return (FuncCallContext *) fcinfo->flinfo;
}
void end_MultiFuncCall(FunctionCallInfo fcinfo, FuncCallContext *funcctx) {
    fcinfo->flinfo = 0;
}
#define PG_RETURN_DATUM(x) return (x)
#define SRF_PERCALL_SETUP() per_MultiFuncCall(fcinfo)
#define SRF_RETURN_NEXT(_funcctx, _result) \\
    do { \\
        ReturnSetInfo *rsi; \\
        (_funcctx)->call_cntr++; \\
        rsi = (ReturnSetInfo *) fcinfo->context; \\
        rsi->isDone = ExprMultipleResult; \\
        PG_RETURN_DATUM(_result); \\
    } while (0)
#define SRF_RETURN_NEXT_NULL(_funcctx) \\
    do { \\
        ReturnSetInfo *rsi; \\
        (_funcctx)->call_cntr++; \\
        rsi = (ReturnSetInfo *) fcinfo->context; \\
        rsi->isDone = ExprMultipleResult; \\
        PG_RETURN_NULL(); \\
    } while (0)
#define SRF_RETURN_DONE(_funcctx) \\
    do { \\
        ReturnSetInfo *rsi; \\
        end_MultiFuncCall(fcinfo, _funcctx); \\
        rsi = (ReturnSetInfo *) fcinfo->context; \\
        rsi->isDone = ExprEndResult; \\
        PG_RETURN_NULL(); \\
    } while (0)
"""

CASES = """
Datum value(PG_FUNCTION_ARGS) { return 1; }
Datum returns_null(PG_FUNCTION_ARGS) { if (PG_ARGISNULL(0)) PG_RETURN_NULL(); return 1; }
Datum writes_false(PG_FUNCTION_ARGS) { fcinfo->isnull = 0; return 1; }
Datum writes_variable(PG_FUNCTION_ARGS) { _Bool b = PG_ARGISNULL(0); fcinfo->isnull = b; return 1; }
Datum takes_address(PG_FUNCTION_ARGS) { take_flag(&fcinfo->isnull); return 1; }
Datum increments(PG_FUNCTION_ARGS) { fcinfo->isnull++; return 1; }
Datum or_assigns(PG_FUNCTION_ARGS) { fcinfo->isnull |= PG_ARGISNULL(0); return 1; }
Datum writes_an_argument(PG_FUNCTION_ARGS) { fcinfo->args[0].isnull = 1; return 1; }
Datum writes_another_call(PG_FUNCTION_ARGS) {
    FunctionCallInfoBaseData other;
    FunctionCallInfo call = &other;
    call->isnull = 1;
    return 1;
}

static Datum helper_null(FunctionCallInfo info, int x) { if (x) { info->isnull = 1; } return 0; }
static Datum helper_value(int x, FunctionCallInfo info) { return x + info->nargs; }
Datum hands_first(PG_FUNCTION_ARGS) { return helper_null(fcinfo, 1); }
Datum hands_last(PG_FUNCTION_ARGS) { return helper_value(1, fcinfo); }
Datum hands_undefined(PG_FUNCTION_ARGS) { return undefined_helper(fcinfo); }

Datum dead_after_error(PG_FUNCTION_ARGS) { ereport(ERROR, 0); PG_RETURN_NULL(); }
Datum live_after_warning(PG_FUNCTION_ARGS) { ereport(WARNING, 0); PG_RETURN_NULL(); }
Datum live_after_label(PG_FUNCTION_ARGS) {
    if (PG_ARGISNULL(0)) goto out;
    ereport(ERROR, 0);
out:
    PG_RETURN_NULL();
}
Datum live_after_conditional_error(PG_FUNCTION_ARGS) {
    if (PG_ARGISNULL(0)) ereport(ERROR, 0);
    PG_RETURN_NULL();
}
Datum live_after_a_call(PG_FUNCTION_ARGS) { errfinish(); PG_RETURN_NULL(); }
Datum dead_in_its_case(PG_FUNCTION_ARGS) {
    switch (fcinfo->nargs) {
        case 1:
            ereport(ERROR, 0);
            PG_RETURN_NULL();
        default:
            return 1;
    }
}
Datum live_in_next_case(PG_FUNCTION_ARGS) {
    switch (fcinfo->nargs) {
        case 1:
            ereport(ERROR, 0);
        case 2:
            PG_RETURN_NULL();
    }
    return 1;
}
Datum loop_left_by_break(PG_FUNCTION_ARGS) {
    do { if (PG_ARGISNULL(0)) break; ereport(ERROR, 0); } while (0);
    PG_RETURN_NULL();
}
Datum live_in_nested_label(PG_FUNCTION_ARGS) {
    if (PG_ARGISNULL(0)) goto retry;
    ereport(ERROR, 0);
    if (fcinfo->nargs > 1) {
retry:
        PG_RETURN_NULL();
    }
    return 1;
}
Datum live_after_untaken_label(PG_FUNCTION_ARGS) {
    if (PG_ARGISNULL(0)) goto again;
    if (1) ereport(ERROR, 0); else { again: ; }
    PG_RETURN_NULL();
}
Datum dead_switch_after_error(PG_FUNCTION_ARGS) {
    ereport(ERROR, 0);
    switch (fcinfo->nargs) { case 1: PG_RETURN_NULL(); }
    return 1;
}
Datum through_pointer(PG_FUNCTION_ARGS) { PGFunction f = value; return f(fcinfo); }
Datum stored(PG_FUNCTION_ARGS) { FunctionCallInfo saved = fcinfo; return saved->nargs; }

static Datum ping(FunctionCallInfo info, int n);
static Datum pong(FunctionCallInfo info, int n) { return n ? ping(info, n - 1) : 0; }
static Datum ping(FunctionCallInfo info, int n) { return n ? pong(info, n - 1) : 0; }
Datum in_a_cycle(PG_FUNCTION_ARGS) { return ping(fcinfo, 3); }

static Datum writes(FunctionCallInfo info) { info->isnull = 1; return 0; }
static Datum back(FunctionCallInfo info, int n);
static Datum forth(FunctionCallInfo info, int n) { return n ? back(info, n) : writes(info); }
static Datum back(FunctionCallInfo info, int n) { return forth(info, n - 1); }
Datum via_forth(PG_FUNCTION_ARGS) { return forth(fcinfo, 2); }
Datum via_back(PG_FUNCTION_ARGS) { return back(fcinfo, 2); }

int no_call_info(int n) { return n + 1; }

static Datum end_set(FunctionCallInfo info) { return 0; }
Datum series(PG_FUNCTION_ARGS) {
    FuncCallContext *funcctx = SRF_PERCALL_SETUP();
    if (funcctx->call_cntr < 3)
        SRF_RETURN_NEXT(funcctx, funcctx->call_cntr);
    else
        SRF_RETURN_DONE(funcctx);
}
Datum series_null(PG_FUNCTION_ARGS) {
    FuncCallContext *funcctx = SRF_PERCALL_SETUP();
    if (funcctx->call_cntr < 3)
        SRF_RETURN_NEXT_NULL(funcctx);
    SRF_RETURN_DONE(funcctx);
}
Datum series_null_after_done(PG_FUNCTION_ARGS) {
    FuncCallContext *funcctx = SRF_PERCALL_SETUP();
    if (funcctx->call_cntr >= 3)
        SRF_RETURN_DONE(funcctx);
    PG_RETURN_NULL();
}
Datum materializes(PG_FUNCTION_ARGS) {
    ReturnSetInfo *rsinfo = (ReturnSetInfo *) fcinfo->context;
    rsinfo->returnMode = SFRM_Materialize;
    return 0;
}
static void into_tuplestore(FunctionCallInfo info) {
    ReturnSetInfo *rsinfo = (ReturnSetInfo *) info->context;
    rsinfo->returnMode = SFRM_Materialize;
}
Datum materializes_by_helper(PG_FUNCTION_ARGS) { into_tuplestore(fcinfo); return 0; }
Datum ends_by_helper(PG_FUNCTION_ARGS) { return end_set(fcinfo); }
"""


@pytest.fixture(scope="module")
def readings(tmp_path_factory: pytest.TempPathFactory) -> g.Readings:
    folder = tmp_path_factory.mktemp("unit")
    file = folder / "unit.c"
    file.write_text(PRELUDE + CASES)
    unit = g.Unit(str(file), str(folder), ("-working-directory", str(folder)))
    return g.Readings(g.read_unit(unit))


@pytest.mark.parametrize(
    "function,never_null",
    [
        ("value", True),
        ("returns_null", False),  # PG_RETURN_NULL()
        ("writes_false", True),  # isnull = false is no NULL
        ("writes_variable", False),
        ("takes_address", False),  # &fcinfo->isnull may be written
        ("increments", False),
        ("or_assigns", False),
        ("writes_an_argument", True),  # args[0].isnull isn't the call's
        ("writes_another_call", True),  # nor another call info's
        ("hands_first", False),  # its helper writes
        ("hands_last", True),  # its helper doesn't
        ("hands_undefined", False),  # a helper that can't be read
        ("dead_after_error", True),  # ereport(ERROR) never returns
        ("live_after_warning", False),  # ereport(WARNING) does
        ("live_after_label", False),  # a goto reaches the label
        ("live_after_conditional_error", False),
        ("live_after_a_call", False),  # a call returns
        ("dead_in_its_case", True),
        ("live_in_next_case", False),  # case 2 is reached
        ("loop_left_by_break", False),  # the break skips the error
        ("live_in_nested_label", False),  # a goto reaches a label inside the if
        ("live_after_untaken_label", False),  # and one in a branch never taken
        ("dead_switch_after_error", True),  # its cases are reached through it only
        ("through_pointer", False),  # a call through a pointer can't be followed
        ("stored", False),  # the call info kept in a variable
        ("in_a_cycle", True),  # hand-overs in a cycle, none writing
        ("via_forth", False),  # a cycle of hand-overs, one of which writes
        ("via_back", False),  # the same cycle, entered by its other function
    ],
)
def test_rule(readings: g.Readings, function: str, never_null: bool) -> None:
    """a C function's call info: whether it may set its isnull"""
    assert readings.never_null(function) is never_null


@pytest.mark.parametrize(
    "function,never_null_rows",
    [
        ("series", True),  # SRF_RETURN_DONE's write ends the set
        ("series_null", False),  # SRF_RETURN_NEXT_NULL gives a NULL row
        ("series_null_after_done", False),  # a write outside SRF_RETURN_DONE's block
        ("materializes", False),  # the rows go to a tuplestore
        ("materializes_by_helper", False),  # through a hand-over
        ("ends_by_helper", True),  # a helper that sets nothing
        ("value", True),
        ("returns_null", False),
    ],
)
def test_rule_rows(readings: g.Readings, function: str, never_null_rows: bool) -> None:
    """a set-returning C function's call info: whether it may give a NULL row"""
    assert readings.never_null_rows(function) is never_null_rows


def test_body_hash(readings: g.Readings) -> None:
    """a definition's hash is its text's SHA-256, its signature to its closing brace"""
    text = b"Datum value(PG_FUNCTION_ARGS) { return 1; }"
    assert readings.body("value") == hashlib.sha256(text).hexdigest()[:16]


def test_body_hash_without_call_info(readings: g.Readings) -> None:
    """a function of the unit's own file is hashed even without a call info: a hand entry
    may read one (array_exec_setup installs the NULL-subscript check)"""
    text = b"int no_call_info(int n) { return n + 1; }"
    assert readings.body("no_call_info") == hashlib.sha256(text).hexdigest()[:16]


def test_units_name_a_call_info(tmp_path: Path) -> None:
    """only the C files naming the call info are read: no other defines a function
    taking one"""
    sources = {
        "reads.c": "Datum f(PG_FUNCTION_ARGS) { return 0; }",
        "hands.c": "static Datum g(FunctionCallInfo info) { return 0; }",
        "other.c": "int h(int x) { return x; }",
    }
    for name, text in sources.items():
        (tmp_path / name).write_text(text)
    commands = [
        {
            "directory": str(tmp_path),
            "file": f,
            "output": f"{f}.o",
            "command": f"cc {f}",
        }
        for f in sources
    ]
    (tmp_path / "compile_commands.json").write_text(json.dumps(commands))
    # ninja -t query's answer: the objects the executable is linked from
    ninja = tmp_path / "ninja"
    objects = "".join(f"    {f}.o\\n" for f in sources)
    ninja.write_text(f"#!/bin/sh\nprintf 'postgres:\\n  input: link\\n{objects}'\n")
    ninja.chmod(0o755)
    found = g.units(tmp_path, "/resource", str(ninja))
    assert [Path(u.file).name for u in found] == ["hands.c", "reads.c"]


def test_bki(tmp_path: Path) -> None:
    """the bootstrap file's rows: words, quoted values, _null_"""
    bki = tmp_path / "postgres.bki"
    bki.write_text(
        "# PostgreSQL 18\n"
        "create pg_proc 1255 bootstrap rowtype_oid 81\n"
        " (\n oid = oid ,\n proname = name ,\n proargtypes = oidvector ,\n"
        " prosrc = text\n )\n"
        "insert ( 177 int4pl '23 23' int4pl )\n"
        "insert ( 1 'it''s' _null_ 'a \\'b' )\n"
        "close pg_proc\n"
    )
    rows = g.read_bki(bki)["pg_proc"]
    assert rows == [
        {"oid": "177", "proname": "int4pl", "proargtypes": "23 23", "prosrc": "int4pl"},
        {"oid": "1", "proname": "it's", "proargtypes": None, "prosrc": "a 'b"},
    ]
