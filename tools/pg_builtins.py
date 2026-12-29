"""The built-ins file of a PostgreSQL major, generated from PostgreSQL's own C source: the
built-in routines that never return NULL from values (tools/README.md).

    python -m tools.pg_builtins --resource-dir <dir> --out-dir <dir> <build>...

Each <build> is a meson build directory of PostgreSQL's source at a release tag of the
major, set up with CC=clang as the Debian server is built, its generated files made: one per
published release (tools/Dockerfile). A server runs one of them, so the file holds what is
true in every one. In each, the catalog is the build's postgres.bki (genbki.pl's reading of
pg_proc.dat, what initdb loads), and each C file of the postgres executable is parsed by
libclang with the flags of its compile command (compile_commands.json).

The rules (tools/README.md, "The rules"): a C function returns NULL only by setting isnull
on its call info (fcinfo). It may when one of its live statements writes it, when it hands
its call info to a function that may, or when the call info goes where it can't be
followed. What follows an error report in its block is dead, up to a label. Every doubt
is "may". What was read by hand, the major's pg<major>_hand.py beside the file, is checked
against each build's code; its MAYBE_NULL leaves the file, a NULL only a server built
without a library returns."""

from __future__ import annotations

import argparse
import ctypes
import hashlib
import json
import os
import re
import shlex
import subprocess
import sys
from collections.abc import Callable, Iterator, Sequence
from concurrent.futures import ProcessPoolExecutor
from dataclasses import dataclass, field
from functools import cache
from importlib import import_module
from pathlib import Path
from types import ModuleType

import clang.cindex as ci

from sqlforge.introspection.builtins import Entry

# the call info's type, FunctionCallInfo (fmgr.h), as libclang spells it
CALL_INFO = "struct FunctionCallInfoBaseData *"
# how a C file names it in a function's parameters: PG_FUNCTION_ARGS expands to
# FunctionCallInfo fcinfo, FunctionCallInfoBaseData * holds the name too
CALL_INFO_NAMES = (b"PG_FUNCTION_ARGS", b"FunctionCallInfo")
# pg_language's OID of internal: a C function linked into the postgres executable
LANGUAGE_INTERNAL = "12"
# pg_type's OID of the pseudo-type internal. No query gives a value of it to a function:
# only a function returning internal makes one, and such a function takes one (CREATE
# FUNCTION refuses the others, opr_sanity checks the built-ins)
TYPE_INTERNAL = "2281"
# SetFunctionReturnMode's (execnodes.h): a set-returning function that names it puts its
# rows in a tuplestore, with NULLs of their own
MATERIALIZE = "SFRM_Materialize"
# pg_type's OID of record, a row type (type_is_rowtype)
TYPE_RECORD = "2249"
# cursor kinds, by their names in libclang's bindings: implicit casts and parentheses, the
# same value
TRANSPARENT = frozenset({"UNEXPOSED_EXPR", "PAREN_EXPR"})
# clang's CXBinaryOperatorKind and CXUnaryOperatorKind (Index.h)
ASSIGN = 22
WRITING_UNARY = frozenset({1, 2, 3, 4, 5})  # x++, x--, ++x, --x, &x
# pg_proc's OID of array_subscript_handler, every true array type's subscript handler
# (F_ARRAY_SUBSCRIPT_HANDLER)
ARRAY_SUBSCRIPT_HANDLER = "6179"
# the types format_type_be names as the SQL standard does (format_type_extended)
SQL_TYPE_NAMES = {
    "bit": "bit",
    "bool": "boolean",
    "bpchar": "character",
    "float4": "real",
    "float8": "double precision",
    "int2": "smallint",
    "int4": "integer",
    "int8": "bigint",
    "numeric": "numeric",
    "interval": "interval",
    "time": "time without time zone",
    "timetz": "time with time zone",
    "timestamp": "timestamp without time zone",
    "timestamptz": "timestamp with time zone",
    "varbit": "bit varying",
    "varchar": "character varying",
    "json": "json",
}
# pg_aggregate's functions, those of its moving-aggregate implementation (aggm*) too
AGGREGATE_STEPS = (
    "aggtransfn",
    "aggfinalfn",
    "aggmtransfn",
    "aggminvtransfn",
    "aggmfinalfn",
)
# the known cases (tools/README.md, "How a new file is checked"): C functions the file
# must leave maybe NULL from values, or list as never NULL. A difference fails the run
KNOWN_MAYBE = (
    "icu_unicode_version",  # NULL without ICU: the hand file's MAYBE_NULL
    "timestamptz_to_char",  # to_char(timestamptz, text): NULL on infinity
    "extract_timestamptz",  # extract(month FROM timestamptz): NULL on infinity
    "timestamptz_part",  # date_part(text, timestamptz), through its helper
    "jsonb_object_field",  # jsonb -> text: a missing key
    "jsonb_object_field_text",  # jsonb ->> text
    "timestamp_time",  # timestamp::time: NULL on infinity
    "jsonb_int4",  # jsonb::int: NULL on a JSON null
    "path_add",  # path + path: NULL on a closed path
    "array_length",  # NULL on an empty array
    "range_lower",  # lower(anyrange): NULL on an empty range
)
# a set-returning function's rows, never NULL or maybe
KNOWN_MAYBE_ROWS = (
    "array_unnest",  # unnest(anyarray): an element, SRF_RETURN_NEXT_NULL
    "jsonb_array_elements_text",  # a JSON null in a tuplestore, nulls[0]
)
KNOWN_NEVER_ROWS = (
    "generate_series_int4",
    "generate_series_step_int8",
    "jsonb_object_keys",
    "regexp_split_to_table",
)
KNOWN_NEVER = (
    "int4pl",
    "int4div",  # its PG_RETURN_NULL() follows an error report: dead
    "textcat",
    "lower",
    "textlike",
    "numeric_add",
    "int4_numeric",
    "timestamptz_date",
    "now",
    "arraycontains",
)


# -- the catalog: postgres.bki -------------------------------------------------------

type Row = dict[str, str | None]


def read_bki(path: Path) -> dict[str, list[Row]]:
    """each table's rows, from the bootstrap file: `create <table> ...`, its columns
    between `(` and `)`, one `<column> = <type> ,` a line, then one `insert ( <values> )`
    per row; _null_ is NULL, a value that isn't an identifier or a number is quoted
    (bki.sgml, "BKI File Format")"""
    tables: dict[str, list[Row]] = {}
    columns: list[str] = []
    rows: list[Row] = []
    in_columns = False
    for line in path.read_text().splitlines():
        words = line.split()
        if not words:
            continue
        match words[0]:
            case "create":
                columns, rows = [], tables.setdefault(words[1], [])
            case "(":
                in_columns = True
            case ")":
                in_columns = False
            case "insert":
                values = _bki_values(line[line.index("(") + 1 : line.rindex(")")])
                rows.append(dict(zip(columns, values, strict=True)))
            case column if in_columns:
                columns.append(column)
            # open, close, declare index...: no row
            case _:
                pass
    return tables


def _bki_values(text: str) -> list[str | None]:
    """an insert's values: words, or quoted with '' or a backslash for a quote"""
    out: list[str | None] = []
    for m in re.finditer(r"'((?:[^'\\]|\\.|'')*)'|(\S+)", text):
        quoted, word = m.group(1), m.group(2)
        if quoted is not None:
            out.append(quoted.replace("''", "'").replace("\\'", "'"))
        else:
            out.append(None if word == "_null_" else word)
    return out


@dataclass(frozen=True)
class Catalog:
    """a build's built-in routines and types, from its postgres.bki; and its source's
    keywords, which a name written as PostgreSQL writes it needs"""

    procs: dict[int, Row]
    aggregates: dict[int, Row]
    types: dict[str, Row]
    keywords: frozenset[str]

    @classmethod
    def read(cls, build: Path) -> Catalog:
        tables = read_bki(build / "src" / "include" / "catalog" / "postgres.bki")
        info = json.loads((build / "meson-info" / "meson-info.json").read_text())
        kwlist = Path(info["directories"]["source"], "src/include/parser/kwlist.h")
        # PG_KEYWORD("all", ALL, RESERVED_KEYWORD, BARE_LABEL): quote_identifier quotes
        # every keyword but the unreserved ones
        keywords = re.findall(r'PG_KEYWORD\("(\w+)", \w+, (\w+),', kwlist.read_text())
        return cls(
            {int(str(r["oid"])): r for r in tables["pg_proc"]},
            {int(str(r["aggfnoid"])): r for r in tables["pg_aggregate"]},
            {str(r["oid"]): r for r in tables["pg_type"]},
            frozenset(k for k, kind in keywords if kind != "UNRESERVED_KEYWORD"),
        )

    def signature(self, oid: int) -> str:
        """a routine as regprocedure writes it (format_procedure): concat_ws(text,"any")"""
        p = self.procs[oid]
        args = map(self.type_name, str(p["proargtypes"]).split())
        return f"{self.quote(str(p['proname']))}({','.join(args)})"

    def type_name(self, oid: str) -> str:
        """a type as format_type_be writes it: a true array (not oidvector, stored plain)
        as its element's name and [], a name the SQL standard has as the standard writes
        it, any other quoted as an identifier (double precision[], "char", oidvector)"""
        t = self.types[oid]
        array = t["typsubscript"] == ARRAY_SUBSCRIPT_HANDLER and t["typstorage"] != "p"
        name = str(self.types[str(t["typelem"])]["typname"] if array else t["typname"])
        written = SQL_TYPE_NAMES.get(name) or self.quote(name)
        return f"{written}[]" if array else written

    def is_row_type(self, oid: str) -> bool:
        """record, or a composite (type_is_rowtype; no built-in returns a domain)"""
        return oid == TYPE_RECORD or self.types[oid]["typtype"] == "c"

    def quote(self, name: str) -> str:
        """a name as quote_identifier writes it: as is when it is lower-case letters,
        digits and underscores, not starting with a digit, and no keyword but an
        unreserved one"""
        if re.fullmatch("[a-z_][a-z0-9_]*", name) and name not in self.keywords:
            return name
        return '"' + name.replace('"', '""') + '"'

    def c_functions(self) -> Iterator[tuple[int, str]]:
        """each built-in a C function of the postgres executable runs, with its symbol
        (prosrc): a function or a window function, not set-returning, that a query can
        call with values (no argument of type internal: the combine functions of
        parallel aggregation, the planner's support functions...)"""
        for oid, p in sorted(self.procs.items()):
            if (
                p["prolang"] == LANGUAGE_INTERNAL
                and p["prokind"] in ("f", "w")
                and p["proretset"] == "f"
                and TYPE_INTERNAL not in str(p["proargtypes"]).split()
            ):
                yield oid, str(p["prosrc"])

    def set_returning_functions(self) -> Iterator[tuple[int, str]]:
        """each built-in set-returning C function of the postgres executable whose rows
        are one value each (no row type), that a query can call with values, with its
        symbol"""
        for oid, p in sorted(self.procs.items()):
            if (
                p["prolang"] == LANGUAGE_INTERNAL
                and p["prokind"] == "f"
                and p["proretset"] == "t"
                and TYPE_INTERNAL not in str(p["proargtypes"]).split()
                and not self.is_row_type(str(p["prorettype"]))
            ):
                yield oid, str(p["prosrc"])


# -- the units: the C files of the postgres executable --------------------------------


@dataclass(frozen=True)
class Unit:
    """a C file of the postgres executable, with its compile command's directory and
    flags"""

    file: str
    directory: str
    args: tuple[str, ...]


def units(build: Path, resource_dir: str, ninja: str) -> list[Unit]:
    """the C files compiled into the postgres executable that name the call info: the
    objects and static libraries ninja links it from (its own reading of the build,
    ninja -t query), a library's objects in its .p folder. A file that doesn't name it
    defines no function taking one (193 of REL_18_7's 864 do); one naming it through an
    alias would only leave its functions unread, maybe NULL"""
    query = subprocess.run(
        [ninja, "-C", str(build), "-t", "query", "src/backend/postgres"],
        check=True,
        capture_output=True,
        text=True,
    ).stdout
    inputs = {w.removeprefix("| ") for w in map(str.strip, query.splitlines())}
    objects = {w for w in inputs if w.endswith(".o")}
    folders = {w + ".p" for w in inputs if w.endswith(".a") and not w.startswith("/")}
    out = []
    for e in json.loads((build / "compile_commands.json").read_text()):
        if e["output"] in objects or str(Path(e["output"]).parent) in folders:
            file = os.path.normpath(os.path.join(e["directory"], e["file"]))
            text = Path(file).read_bytes()
            if any(name in text for name in CALL_INFO_NAMES):
                out.append(Unit(file, e["directory"], _flags(e, resource_dir)))
    return sorted(out, key=lambda u: u.file)


def _flags(entry: dict[str, str], resource_dir: str) -> tuple[str, ...]:
    """the compile command's flags, without its output, its dependency file and its
    input; its relative paths the build directory's, the compiler's own headers from
    its resource directory"""
    out, skip = [], False
    for w in shlex.split(entry["command"])[1:]:
        if skip:
            skip = False
        elif w in ("-o", "-MQ", "-MF", "-MT"):
            skip = True
        elif w not in ("-c", "-MD", "-MMD", "--", entry["file"]):
            out.append(w)
    directory = entry["directory"]
    return (*out, "-working-directory", directory, "-resource-dir", resource_dir)


# -- libclang ------------------------------------------------------------------------


def load(path: str) -> None:
    """libclang from this shared library, in a process that hasn't used it yet"""
    ci.Config.set_library_file(path)


class _Clang:
    """the functions of libclang its bindings don't wrap: clang's constant folding, an
    operator's kind"""

    def __init__(self, lib: ctypes.CDLL) -> None:
        self.lib = lib
        lib.clang_Cursor_Evaluate.argtypes = [ci.Cursor]
        lib.clang_Cursor_Evaluate.restype = ctypes.c_void_p
        lib.clang_EvalResult_getKind.argtypes = [ctypes.c_void_p]
        lib.clang_EvalResult_getKind.restype = ctypes.c_int
        lib.clang_EvalResult_getAsLongLong.argtypes = [ctypes.c_void_p]
        lib.clang_EvalResult_getAsLongLong.restype = ctypes.c_longlong
        lib.clang_EvalResult_dispose.argtypes = [ctypes.c_void_p]
        lib.clang_getCursorBinaryOperatorKind.argtypes = [ci.Cursor]
        lib.clang_getCursorBinaryOperatorKind.restype = ctypes.c_int
        lib.clang_getCursorUnaryOperatorKind.argtypes = [ci.Cursor]
        lib.clang_getCursorUnaryOperatorKind.restype = ctypes.c_int

    def const(self, c: ci.Cursor) -> int | None:
        """the integer clang folds an expression to, None for no constant integer"""
        r = self.lib.clang_Cursor_Evaluate(c)
        if not r:
            return None
        try:
            # CXEval_Int
            if self.lib.clang_EvalResult_getKind(r) != 1:
                return None
            return self.lib.clang_EvalResult_getAsLongLong(r)
        finally:
            self.lib.clang_EvalResult_dispose(r)

    def binary_operator(self, c: ci.Cursor) -> int:
        return self.lib.clang_getCursorBinaryOperatorKind(c)

    def unary_operator(self, c: ci.Cursor) -> int:
        return self.lib.clang_getCursorUnaryOperatorKind(c)


@cache
def clang() -> _Clang:
    return _Clang(ctypes.CDLL(ci.conf.get_filename()))


# -- one unit: each function's reading of its call info -------------------------------


@dataclass
class Reading:
    """what a function does with one of its parameters, a call info: whether its own code
    may set its isnull (a write, or the call info where it can't be followed), and the
    functions it hands it to (callee, static, the position). Read as a set-returning
    function's (may_row), whether it may give a NULL row: a write that doesn't end the set
    (SRF_RETURN_DONE's), or rows it puts in a tuplestore (SFRM_Materialize), whose NULLs
    the call info doesn't carry"""

    may: bool = False
    may_row: bool = False
    handovers: set[tuple[str, bool, int]] = field(default_factory=set)


@dataclass(frozen=True)
class Definition:
    """a function defined in a unit: its USR (clang's name for it across units), whether
    it is static, its unit, its text's SHA-256 ("" for a header's), its call infos'
    readings by position"""

    usr: str
    name: str
    internal: bool
    unit: str
    body: str
    readings: dict[int, Reading]


def read_unit(unit: Unit) -> list[Definition]:
    """every function the unit defines that takes a call info, and every one of the
    unit's own file: its text's hash when it is of that file, its call infos' readings"""
    tu = ci.Index.create().parse(unit.file, args=list(unit.args))
    errors = [str(d) for d in tu.diagnostics if d.severity >= ci.Diagnostic.Error]
    if errors:
        raise RuntimeError(f"{unit.file}: {errors[:3]}")
    text = Path(unit.file).read_bytes()
    out = []
    for c in tu.cursor.get_children():
        # the headers bring thousands of declarations: the cheapest test first
        if c.kind.name != "FUNCTION_DECL" or not c.is_definition():
            continue
        infos: dict[int, ci.Cursor] = {}
        if "FunctionCallInfo" in c.type.spelling:
            infos = {
                i: p
                for i, p in enumerate(c.get_arguments())
                if p.type.get_canonical().spelling == CALL_INFO
            }
        own = c.location.file is not None and c.location.file.name == unit.file
        # one of the unit's own file is hashed even without a call info: a hand entry
        # may read one (array_exec_setup installs the check that makes a NULL
        # subscript give NULL)
        if not infos and not own:
            continue
        readings: dict[int, Reading] = {}
        if infos:
            body = next(k for k in c.get_children() if k.kind.name == "COMPOUND_STMT")
            readings = {i: _Walk.read(body, p) for i, p in infos.items()}
        # its text, from its signature to its closing brace
        start, end = c.extent.start.offset, c.extent.end.offset
        out.append(
            Definition(
                c.get_usr(),
                c.spelling,
                c.linkage.name == "INTERNAL",
                unit.file,
                hashlib.sha256(text[start:end]).hexdigest()[:16] if own else "",
                readings,
            )
        )
    return out


def _strip(c: ci.Cursor) -> ci.Cursor:
    """through implicit casts and parentheses"""
    while c.kind.name in TRANSPARENT:
        children = list(c.get_children())
        if len(children) != 1:
            return c
        c = children[0]
    return c


class _Walk:
    """one function's body, for one call info X: every live use of X"""

    def __init__(self, param: ci.Cursor) -> None:
        self.param = param
        self.reading = Reading()
        # in a block, after SRF_RETURN_DONE's isDone = ExprEndResult: its isnull write
        # ends the set, no row
        self.ending = False

    @classmethod
    def read(cls, body: ci.Cursor, param: ci.Cursor) -> Reading:
        walk = cls(param)
        walk.visit(body)
        return walk.reading

    def is_x(self, c: ci.Cursor) -> bool:
        c = _strip(c)
        return c.kind.name == "DECL_REF_EXPR" and c.referenced == self.param

    def is_result_isnull(self, c: ci.Cursor) -> bool:
        """X->isnull: the call's own NULL, not an argument's (X->args[i].isnull)"""
        c = _strip(c)
        if c.kind.name != "MEMBER_REF_EXPR":
            return False
        f = c.referenced
        return (
            f is not None
            and f.spelling == "isnull"
            and f.semantic_parent.spelling == "FunctionCallInfoBaseData"
            and self.is_x(next(c.get_children()))
        )

    def visit(self, c: ci.Cursor) -> None:
        match c.kind.name:
            # a block: the statements a path reaches
            case "COMPOUND_STMT":
                ending = self.ending
                for s, _ in _live(c):
                    self.visit(s)
                    self.ending = self.ending or _ends_set(s)
                self.ending = ending
                return
            # X itself where it isn't a member's base nor a call's argument: stored,
            # cast, compared, returned... it can't be followed. SFRM_Materialize: the
            # rows go to a tuplestore (InitMaterializedSRF sets it)
            case "DECL_REF_EXPR":
                if c.referenced == self.param:
                    self.reading.may = self.reading.may_row = True
                elif c.referenced is not None and c.referenced.spelling == MATERIALIZE:
                    self.reading.may_row = True
                return
            # X->field, read or written: X->isnull written is its operator's case
            case "MEMBER_REF_EXPR":
                base = next(c.get_children(), None)
                if base is not None and not self.is_x(base):
                    self.visit(base)
                return
            case "CALL_EXPR":
                self.call(c)
                return
            # X->isnull = v, but for false
            case "BINARY_OPERATOR":
                lhs, rhs = c.get_children()
                assign = clang().binary_operator(c) == ASSIGN
                if assign and self.is_result_isnull(lhs) and clang().const(rhs) != 0:
                    self.write()
            # X->isnull |= v...
            case "COMPOUND_ASSIGNMENT_OPERATOR":
                if self.is_result_isnull(next(c.get_children())):
                    self.write()
            # X->isnull++, &X->isnull...
            case "UNARY_OPERATOR":
                writing = clang().unary_operator(c) in WRITING_UNARY
                if writing and self.is_result_isnull(next(c.get_children())):
                    self.write()
            # any other node: what it holds
            case _:
                pass
        for child in c.get_children():
            self.visit(child)

    def write(self) -> None:
        """X->isnull set: the call's NULL, or in SRF_RETURN_DONE the set's end"""
        self.reading.may = True
        if not self.ending:
            self.reading.may_row = True

    def call(self, c: ci.Cursor) -> None:
        """X as an argument: handed to a function defined somewhere, else lost (a call
        through a pointer: FunctionCallInvoke, fn_addr)"""
        self.visit(next(c.get_children()))
        callee = c.referenced
        for i, a in enumerate(c.get_arguments()):
            if not self.is_x(a):
                self.visit(a)
            elif callee is not None and callee.kind.name == "FUNCTION_DECL":
                internal = callee.linkage.name == "INTERNAL"
                self.reading.handovers.add((callee.get_usr(), internal, i))
            else:
                self.reading.may = self.reading.may_row = True


def _ends_set(s: ci.Cursor) -> bool:
    """rsi->isDone = ExprEndResult, SRF_RETURN_DONE's: the set's last call"""
    if s.kind.name != "BINARY_OPERATOR" or clang().binary_operator(s) != ASSIGN:
        return False
    lhs, rhs = (_strip(k) for k in s.get_children())
    field = lhs.referenced if lhs.kind.name == "MEMBER_REF_EXPR" else None
    return (
        field is not None
        and field.spelling == "isDone"
        and field.semantic_parent.spelling == "ReturnSetInfo"
        and rhs.kind.name == "DECL_REF_EXPR"
        and rhs.spelling == "ExprEndResult"
    )


def _live(block: ci.Cursor) -> Iterator[tuple[ci.Cursor, bool]]:
    """each statement of a block a path reaches, and whether it never completes: what
    follows one that never completes is dead, up to the next statement that is or holds
    a label (a goto, a case can reach it).

        ereport(ERROR, ...);
        PG_RETURN_NULL();    -- dead: "keep compiler quiet", after int4div's error"""
    dead = False
    for s in block.get_children():
        if dead and _reachable_label(s):
            dead = False
        if not dead:
            dead = _never_completes(s)
            yield s, dead


def _never_completes(s: ci.Cursor) -> bool:
    """s never ends normally: an error report at a constant level of ERROR or above
    (ereport and elog end with if (<constant>) pg_unreachable()), pg_unreachable(); a
    labeled statement, a block or a do { } while that ends with one, the latter with no
    break or continue of its own; an if whose constant condition takes such a branch"""
    match s.kind.name:
        case "LABEL_STMT" | "CASE_STMT" | "DEFAULT_STMT":
            return _never_completes(list(s.get_children())[-1])
        case "COMPOUND_STMT":
            live = list(_live(s))
            return bool(live) and live[-1][1]
        case "DO_STMT":
            body = next(s.get_children())
            return _never_completes(body) and not _leaves(body)
        # a constant condition: the branch taken decides, but a goto can still enter
        # the other one at a label
        case "IF_STMT":
            condition, *branches = s.get_children()
            value = clang().const(condition)
            if value is None:
                return False
            taken, other = (
                (branches[:1], branches[1:]) if value else (branches[1:], branches[:1])
            )
            return (
                bool(taken)
                and _never_completes(taken[0])
                and not any(map(_reachable_label, other))
            )
        # pg_unreachable(), __builtin_unreachable() with clang
        case _:
            s = _strip(s)
            fn = s.referenced if s.kind.name == "CALL_EXPR" else None
            return fn is not None and fn.spelling == "__builtin_unreachable"


def _reachable_label(c: ci.Cursor) -> bool:
    """c is or holds a label a jump from outside c can reach: a goto's anywhere; a case or
    a default, but those of a switch inside c, reached only through it.

        ereport(ERROR, ...);
        if (x) { retry: PG_RETURN_NULL(); }    -- live: a goto retry above reaches it"""
    match c.kind.name:
        case "LABEL_STMT" | "CASE_STMT" | "DEFAULT_STMT":
            return True
        case "SWITCH_STMT":
            return any(x.kind.name == "LABEL_STMT" for x in c.walk_preorder())
        case _:
            return any(map(_reachable_label, c.get_children()))


def _leaves(c: ci.Cursor) -> bool:
    """c holds a break or a continue of the loop it is the body of: not one of a loop
    inside it"""
    match c.kind.name:
        case "BREAK_STMT" | "CONTINUE_STMT":
            return True
        case "FOR_STMT" | "WHILE_STMT" | "DO_STMT":
            return False
        # a break there is the switch's; a continue is still the loop's
        case "SWITCH_STMT":
            return any(x.kind.name == "CONTINUE_STMT" for x in c.walk_preorder())
        case _:
            return any(map(_leaves, c.get_children()))


# -- every unit: what may return NULL -------------------------------------------------

# a call info: its function's scope (its unit for a static one, else ""), its USR, its
# position
type Key = tuple[str, str, int]


class Readings:
    """every definition of the postgres executable, and whether a function may set its
    call info's isnull: by its own code, or by a function it hands the call info to"""

    def __init__(self, definitions: Sequence[Definition]) -> None:
        self.by_key: dict[tuple[str, str], Definition] = {}
        for d in definitions:
            # a static function is its unit's (a header's static inline one is defined
            # in each unit including it); any other has one definition, the first found
            self.by_key.setdefault((d.unit if d.internal else "", d.usr), d)
        self._infos: dict[Key, tuple[Definition, Reading]] = {
            (scope, usr, i): (d, r)
            for (scope, usr), d in self.by_key.items()
            for i, r in d.readings.items()
        }
        self._may = self._closure(lambda r: r.may)
        self._may_row = self._closure(lambda r: r.may_row)

    def _closure(self, own: Callable[[Reading], bool]) -> set[Key]:
        """the call infos that may: by their own code first, then by a hand-over to one
        that may, until nothing changes. A cycle of hand-overs may only if one of them
        does by its own code; a call info no definition reads (none found, or not a call
        info) may"""
        may = {k for k, (_, r) in self._infos.items() if own(r)}
        changed = True
        while changed:
            changed = False
            for k, (d, r) in self._infos.items():
                if k not in may and any(
                    (key := (d.unit if internal else "", callee, i)) not in self._infos
                    or key in may
                    for callee, internal, i in r.handovers
                ):
                    may.add(k)
                    changed = True
        return may

    def may_null(self, scope: str, usr: str, position: int) -> bool:
        """a call info no definition reads (none found, or not a call info) may"""
        k = (scope, usr, position)
        return k not in self._infos or k in self._may

    def never_null(self, symbol: str) -> bool:
        """a C function of the executable, called, never sets its isnull"""
        return not self.may_null("", f"c:@F@{symbol}", 0)

    def never_null_rows(self, symbol: str) -> bool:
        """a set-returning C function of the executable gives no NULL row: each call
        that gives one returns its value (SRF_RETURN_NEXT), none a NULL"""
        k = ("", f"c:@F@{symbol}", 0)
        return k in self._infos and k not in self._may_row

    def body(self, name: str) -> str:
        """the hash of a function of the executable, by its name"""
        found = {d.body for d in self.by_key.values() if d.name == name and d.body}
        if len(found) != 1:
            raise RuntimeError(f"{name}: {len(found)} definitions")
        return found.pop()


# -- every build: what holds on each ---------------------------------------------------


@dataclass(frozen=True)
class Build:
    """one build's reading: its folder, its release, its catalog, the routines the rules
    read never NULL, its hand entries' bodies changed since they were read"""

    name: str
    version: str
    version_num: int
    catalog: Catalog
    never: frozenset[int]
    never_rows: frozenset[int]
    stale: tuple[str, ...]


def read_build(
    path: Path, resource_dir: str, ninja: str, libclang: str, jobs: int
) -> Build:
    """a build's C files read, its hand entries checked against them"""
    catalog = Catalog.read(path)
    todo = units(path, resource_dir, ninja)
    print(f"{path.name}: {len(todo)} C files to read", file=sys.stderr)
    with ProcessPoolExecutor(jobs, initializer=load, initargs=(libclang,)) as p:
        readings = Readings([d for found in p.map(read_unit, todo) for d in found])
    config = path / "src" / "include" / "pg_config.h"
    version_num = int(_define(config, "PG_VERSION_NUM"))
    return Build(
        path.name,
        _define(config, "PG_VERSION"),
        version_num,
        catalog,
        frozenset(o for o, s in catalog.c_functions() if readings.never_null(s)),
        frozenset(
            o
            for o, s in catalog.set_returning_functions()
            if readings.never_null_rows(s)
        ),
        tuple(check_hand(catalog, readings, hand_file(version_num // 10000))),
    )


def hand_file(major: int) -> ModuleType:
    """the major's hand file, beside its generated one: pg18_hand.py"""
    return import_module(f"sqlforge.introspection.builtins.pg{major}_hand")


def check_hand(catalog: Catalog, readings: Readings, hand: ModuleType) -> list[str]:
    """each hand entry is the routine its signature says, of its table's kind, read from
    its own C code (an aggregate's: its steps'); the bodies whose text is none of those
    read, to read again"""
    stale: list[str] = []

    def check(table: Sequence[Entry], kind: str, retset: str = "f") -> None:
        for e in table:
            p = catalog.procs[e.oid]
            found = (catalog.signature(e.oid), p["prokind"], p["proretset"])
            if found != (e.signature, kind, retset):
                raise RuntimeError(f"{e.oid}: {found[0]} of kind {found[1]}")
            own = {str(p["prosrc"])}
            # an aggregate's steps, and those of its moving-aggregate implementation,
            # which a window whose frame head moves runs instead ("-" for none)
            if kind == "a":
                a = catalog.aggregates[e.oid]
                steps = (a[s] for s in AGGREGATE_STEPS)
                own = {
                    str(catalog.procs[int(str(f))]["prosrc"]) for f in steps if f != "-"
                }
            if not own <= e.read.keys():
                raise RuntimeError(f"{e.signature}: {sorted(own)} not read")
            # a body may differ between releases: each text read has its hash
            for fn, digests in e.read.items():
                if readings.body(fn) not in digests.split():
                    stale.append(f"{e.signature}: {fn} {readings.body(fn)}")

    check(hand.NEVER_NULL, "f")
    check(hand.MAYBE_NULL, "f")
    check(hand.NULL_WHEN, "f")
    check(hand.AGGREGATES, "a")
    check(hand.WINDOW_FUNCTIONS, "w")
    check(hand.FETCH_STRICT, "f")
    check(hand.SET_RETURNING, "f", "t")
    return stale


# -- the file -------------------------------------------------------------------------


def check_known(
    catalog: Catalog, never: frozenset[int], never_rows: frozenset[int]
) -> None:
    """the known cases, read as they must be"""
    symbols = {str(catalog.procs[o]["prosrc"]) for o in never}
    rows = {str(catalog.procs[o]["prosrc"]) for o in never_rows}
    wrong = [s for s in KNOWN_MAYBE if s in symbols]
    wrong += [s for s in KNOWN_NEVER if s not in symbols]
    wrong += [s for s in KNOWN_MAYBE_ROWS if s in rows]
    wrong += [s for s in KNOWN_NEVER_ROWS if s not in rows]
    if wrong:
        raise RuntimeError(f"known cases read wrong: {wrong}")


def check_set_returning(never_rows: frozenset[int], hand: ModuleType) -> None:
    """one source per set-returning function: the hand file has none the generator
    reads"""
    for e in hand.SET_RETURNING:
        if e.oid in never_rows:
            raise RuntimeError(f"{e.signature}: the generator reads it")


def check_aggregates(catalog: Catalog, never: frozenset[int], hand: ModuleType) -> None:
    """one source per aggregate: the hand file has none the engine decides from
    pg_aggregate, with no final function and a strict transition function never NULL
    (max, bool_and: NULL over no row, or no row with a value)"""
    listed = never | {e.oid for e in hand.NEVER_NULL}
    for e in hand.AGGREGATES:
        a = catalog.aggregates[e.oid]
        transfn = int(str(a["aggtransfn"]))
        strict = catalog.procs[transfn]["proisstrict"] == "t"
        if a["aggfinalfn"] == "-" and strict and transfn in listed:
            raise RuntimeError(f"{e.signature}: its catalog parts decide it")


def write_file(
    catalog: Catalog,
    never: frozenset[int],
    never_rows: frozenset[int],
    builds: Sequence[Build],
) -> str:
    """the file: pglast's header, then sorted by OID, one routine a line with its
    signature, no date"""
    functions = sorted(o for o in never if catalog.procs[o]["prokind"] == "f")
    windows = sorted(o for o in never if catalog.procs[o]["prokind"] == "w")
    versions = ", ".join(dict.fromkeys(b.version for b in builds))
    # the header pglast writes on its generated files, with sqlforge's author and
    # licence (LICENSE), and the releases read on one line
    lines = [
        (
            "# Project:   sqlforge — DO NOT EDIT: automatically extracted by"
            " tools/pg_builtins.py"
        ),
        f"# Versions:  PostgreSQL {versions}",
        "# Author:    Victor Le Couteur",
        "# License:   MIT License",
        "# Copyright: © 2026 Victor Le Couteur",
        "",
        "# fmt: off",
        "NEVER_NULL: frozenset[int] = frozenset({",
        *(f"    {o},  # {catalog.signature(o)}" for o in functions),
        "})",
        "",
        "NEVER_NULL_WINDOW_FUNCTIONS: frozenset[int] = frozenset({",
        *(f"    {o},  # {catalog.signature(o)}" for o in windows),
        "})",
        "",
        "NEVER_NULL_SET_RETURNING: frozenset[int] = frozenset({",
        *(f"    {o},  # {catalog.signature(o)}" for o in sorted(never_rows)),
        "})",
    ]
    return "\n".join(lines) + "\n"


def _define(path: Path, name: str) -> str:
    """a value pg_config.h defines"""
    m = re.search(rf'#define {name} "?([^"\n]+)"?', path.read_text())
    if m is None:
        raise RuntimeError(f"{path}: no {name}")
    return m.group(1)


def main() -> None:
    parser = argparse.ArgumentParser(description="the built-ins file of a major")
    parser.add_argument(
        "builds", type=Path, nargs="+", help="a build of each release, each feature set"
    )
    parser.add_argument("--resource-dir", required=True, help="clang's own headers")
    parser.add_argument(
        "--libclang", default=ci.conf.get_filename(), help="the libclang library"
    )
    parser.add_argument(
        "--out-dir", type=Path, required=True, help="where pg<major>.py is written"
    )
    parser.add_argument("--ninja", default="ninja", help="the builds' ninja")
    parser.add_argument("--jobs", type=int, default=os.cpu_count())
    args = parser.parse_args()
    load(args.libclang)
    read = (
        read_build(b.resolve(), args.resource_dir, args.ninja, args.libclang, args.jobs)
        for b in args.builds
    )
    builds = sorted(read, key=lambda b: (b.version_num, b.name))
    majors = {b.version_num // 10000 for b in builds}
    if len(majors) != 1:
        raise RuntimeError(f"builds of several majors: {sorted(majors)}")
    stale = [f"{b.name}: {s}" for b in builds for s in b.stale]
    if stale:
        raise RuntimeError("changed since read, read again:\n  " + "\n  ".join(stale))
    # a server runs one of the builds: a claim must hold on each. What one build alone
    # makes maybe NULL is shown, for the diff's review
    held = frozenset.intersection(*(b.never for b in builds))
    held_rows = frozenset.intersection(*(b.never_rows for b in builds))
    catalog = builds[-1].catalog
    for o in sorted(frozenset.union(*(b.never for b in builds)) - held):
        maybe = ", ".join(b.name for b in builds if o not in b.never)
        print(f"  {catalog.signature(o)}: maybe NULL in {maybe}", file=sys.stderr)
    for o in sorted(frozenset.union(*(b.never_rows for b in builds)) - held_rows):
        maybe = ", ".join(b.name for b in builds if o not in b.never_rows)
        print(f"  {catalog.signature(o)}: a NULL row in {maybe}", file=sys.stderr)
    major = majors.pop()
    hand = hand_file(major)
    # and on a server built without a library the builds have: icu_unicode_version()
    never = held - {e.oid for e in hand.MAYBE_NULL}
    check_known(catalog, never, held_rows)
    check_aggregates(catalog, never, hand)
    check_set_returning(held_rows, hand)
    (args.out_dir / f"pg{major}.py").write_text(
        write_file(catalog, never, held_rows, builds)
    )


if __name__ == "__main__":
    main()
