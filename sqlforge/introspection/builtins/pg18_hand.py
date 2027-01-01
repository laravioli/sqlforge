from __future__ import annotations

from sqlforge.introspection.builtins import (
    AggNull,
    Entry,
    NoRowWith,
    NullWhen,
    RuleEntry,
    SRFNull,
    WindowNull,
)

# Built-ins whose NULL behaviour is checked by-hand against PostgreSQL's C source.
#
# Each entry stores a hash of the C functions it was read from.
# When a release changes one of them, `make builtins` fails and prints the new hash.
# Re-read the function, and if the entry still holds, add the hash next to the old one.

NEVER_NULL: tuple[Entry, ...] = (
    Entry(
        3058,
        'concat("any")',
        {"text_concat": "8d22b8921a2fdb5d", "concat_internal": "dd0cf54e178fbb19"},
        "concat_internal skips NULL arguments; NULL for concat(VARIADIC NULL) only",
    ),
    Entry(
        438,
        'num_nulls("any")',
        {"pg_num_nulls": "ea77ed5d87a3bd55", "count_nulls": "e02f56e7f7e37b0e"},
        "count_nulls fails for a VARIADIC NULL array only",
    ),
    Entry(
        440,
        'num_nonnulls("any")',
        {"pg_num_nonnulls": "7484ad9c1efe998c", "count_nulls": "e02f56e7f7e37b0e"},
        "count_nulls fails for a VARIADIC NULL array only",
    ),
    Entry(
        3198,
        'json_build_array("any")',
        {
            "json_build_array": "eaf2a9f2c1e0d0c1",
            "extract_variadic_args": "4b04520ba2ad5079",
        },
        "extract_variadic_args gives -1 for a VARIADIC NULL array only",
    ),
    Entry(
        3200,
        'json_build_object("any")',
        {
            "json_build_object": "f8513aae0b0b1eae",
            "extract_variadic_args": "4b04520ba2ad5079",
        },
        "extract_variadic_args gives -1 for a VARIADIC NULL array only",
    ),
    Entry(
        3271,
        'jsonb_build_array("any")',
        {
            "jsonb_build_array": "7381e0c1cb25aa28",
            "extract_variadic_args": "4b04520ba2ad5079",
        },
        "extract_variadic_args gives -1 for a VARIADIC NULL array only",
    ),
    Entry(
        3273,
        'jsonb_build_object("any")',
        {
            "jsonb_build_object": "c5206bab7208802c",
            "extract_variadic_args": "4b04520ba2ad5079",
        },
        "extract_variadic_args gives -1 for a VARIADIC NULL array only",
    ),
)

MAYBE_NULL: tuple[Entry, ...] = (
    Entry(
        6099,
        "icu_unicode_version()",
        {"icu_unicode_version": "6386ed675d95bd6e"},
        "#ifdef USE_ICU its version, #else PG_RETURN_NULL(): NULL without ICU",
    ),
)

NULL_WHEN: tuple[RuleEntry[NullWhen], ...] = (
    RuleEntry(
        3059,
        'concat_ws(text,"any")',
        {"text_concat_ws": "da6e66a3d700aacf", "concat_internal": "dd0cf54e178fbb19"},
        "NULL on a NULL separator; concat_internal skips NULL arguments",
        NullWhen.any_of(0),
    ),
    RuleEntry(
        383,
        "array_cat(anycompatiblearray,anycompatiblearray)",
        # 18.7's text, then 18.0 to 18.6's: without the overflow error 18.7 added
        {"array_cat": "d17744cce830ecd8 65880ecad8d6c2d4"},
        "a NULL array is a no-op: NULL when both are",
        NullWhen.all_of(0, 1),
    ),
    RuleEntry(
        3167,
        "array_remove(anycompatiblearray,anycompatible)",
        {"array_remove": "7e30aad85fc78d11"},
        "NULL on a NULL array; a NULL element is searched for",
        NullWhen.any_of(0),
    ),
    # text_format's and split_text's second text, 18.0 and 18.1's, measures a character
    # with pg_mblen, which 18.2 bounded (pg_mblen_range): no NULL changed
    RuleEntry(
        3539,
        'format(text,"any")',
        {"text_format": "1d841fa45df91968 895db8787a375140"},
        "NULL on a NULL format; a VARIADIC NULL array is no argument",
        NullWhen.any_of(0),
    ),
    RuleEntry(
        3540,
        "format(text)",
        {
            "text_format_nv": "6565fe382d812d7a",
            "text_format": "1d841fa45df91968 895db8787a375140",
        },
        "NULL on a NULL format",
        NullWhen.any_of(0),
    ),
    RuleEntry(
        394,
        "string_to_array(text,text)",
        {
            "text_to_array": "0c66b5312955ef21",
            "split_text": "868e13d24d24d821 7109866ce5e66a54",
        },
        "split_text fails on a NULL string only; a NULL delimiter splits by character",
        NullWhen.any_of(0),
    ),
    RuleEntry(
        376,
        "string_to_array(text,text,text)",
        {
            "text_to_array_null": "2436cac7b262882a",
            "text_to_array": "0c66b5312955ef21",
            "split_text": "868e13d24d24d821 7109866ce5e66a54",
        },
        "split_text fails on a NULL string only",
        NullWhen.any_of(0),
    ),
    RuleEntry(
        384,
        "array_to_string(anyarray,text,text)",
        {"array_to_text_null": "25ac18d995813ff1"},
        "NULL on a NULL array or delimiter; a NULL null string is none",
        NullWhen.any_of(0, 1),
    ),
)


_STATE_AT_FIRST_ROW = (
    "the state is made at the first row, the final function NULL without"
)
_COUNTED = "NULL when no row had a value: the final function's count is 0, or no state"
_COUNTED_MOVING = _COUNTED + "; a moving frame's inverse step uncounts a value"

AGGREGATES: tuple[RuleEntry[AggNull], ...] = (
    RuleEntry(
        2335,
        "array_agg(anynonarray)",
        {
            "array_agg_transfn": "5c79da235d306d58",
            "array_agg_finalfn": "4b53b18f399bf81d",
        },
        _STATE_AT_FIRST_ROW,
        NoRowWith.on_no_row(),
    ),
    RuleEntry(
        4053,
        "array_agg(anyarray)",
        {
            "array_agg_array_transfn": "93827a2a5b12881d",
            "array_agg_array_finalfn": "e1e3c19d2010d963",
        },
        _STATE_AT_FIRST_ROW + "; a NULL array raises",
        NoRowWith.on_no_row(),
    ),
    RuleEntry(
        2108,
        "sum(integer)",
        {
            "int4_sum": "202be2cc691fe068",
            "int4_avg_accum": "f95995b03ad1aaa1",
            "int4_avg_accum_inv": "ddc4e26acd52991a",
            "int2int4_sum": "55fe7eae55c30b4b",
        },
        "int4_sum starts its state at the first value, NULL before; a moving frame"
        " counts the values, int2int4_sum NULL on a count of 0",
        NoRowWith.on_no_values(0),
    ),
    RuleEntry(
        2109,
        "sum(smallint)",
        {
            "int2_sum": "7117c14559488643",
            "int2_avg_accum": "e659e7716d35eee2",
            "int2_avg_accum_inv": "4d053efc2557646b",
            "int2int4_sum": "55fe7eae55c30b4b",
        },
        "int2_sum starts its state at the first value, NULL before; a moving frame"
        " counts the values, int2int4_sum NULL on a count of 0",
        NoRowWith.on_no_values(0),
    ),
    RuleEntry(
        2107,
        "sum(bigint)",
        {
            "int8_avg_accum": "1385aca41d11f09d",
            "numeric_poly_sum": "45ac2775744e57fe",
            "int8_avg_accum_inv": "0938f2e002083154",
        },
        _COUNTED_MOVING,
        NoRowWith.on_no_values(0),
    ),
    RuleEntry(
        2114,
        "sum(numeric)",
        {
            "numeric_avg_accum": "8efe0f9df54863d6",
            "numeric_sum": "710b931844729b20",
            "numeric_accum_inv": "f098d35a57ed1af4",
        },
        _COUNTED_MOVING,
        NoRowWith.on_no_values(0),
    ),
    RuleEntry(
        2113,
        "sum(interval)",
        {
            "interval_avg_accum": "cc74ab5916c76417",
            "interval_sum": "a964badd41da306a",
            "interval_avg_accum_inv": "43eed33c4dbc3ebf",
        },
        _COUNTED_MOVING,
        NoRowWith.on_no_values(0),
    ),
    RuleEntry(
        2101,
        "avg(integer)",
        {
            "int4_avg_accum": "f95995b03ad1aaa1",
            "int8_avg": "da2740258ef6a086",
            "int4_avg_accum_inv": "ddc4e26acd52991a",
        },
        _COUNTED_MOVING,
        NoRowWith.on_no_values(0),
    ),
    RuleEntry(
        2102,
        "avg(smallint)",
        {
            "int2_avg_accum": "e659e7716d35eee2",
            "int8_avg": "da2740258ef6a086",
            "int2_avg_accum_inv": "4d053efc2557646b",
        },
        _COUNTED_MOVING,
        NoRowWith.on_no_values(0),
    ),
    RuleEntry(
        2100,
        "avg(bigint)",
        {
            "int8_avg_accum": "1385aca41d11f09d",
            "numeric_poly_avg": "8fcda3d6ee7877ae",
            "int8_avg_accum_inv": "0938f2e002083154",
        },
        _COUNTED_MOVING,
        NoRowWith.on_no_values(0),
    ),
    RuleEntry(
        2103,
        "avg(numeric)",
        {
            "numeric_avg_accum": "8efe0f9df54863d6",
            "numeric_avg": "3162bbe06405877f",
            "numeric_accum_inv": "f098d35a57ed1af4",
        },
        _COUNTED_MOVING,
        NoRowWith.on_no_values(0),
    ),
    RuleEntry(
        2106,
        "avg(interval)",
        {
            "interval_avg_accum": "cc74ab5916c76417",
            "interval_avg": "a76661f5e096d0ed",
            "interval_avg_accum_inv": "43eed33c4dbc3ebf",
        },
        _COUNTED_MOVING,
        NoRowWith.on_no_values(0),
    ),
    RuleEntry(
        2104,
        "avg(real)",
        {"float4_accum": "e2bf8528481e7dfd", "float8_avg": "ddbd53334ccafc94"},
        _COUNTED,
        NoRowWith.on_no_values(0),
    ),
    RuleEntry(
        2105,
        "avg(double precision)",
        {"float8_accum": "a639677039cb30fa", "float8_avg": "ddbd53334ccafc94"},
        _COUNTED,
        NoRowWith.on_no_values(0),
    ),
    RuleEntry(
        3538,
        "string_agg(text,text)",
        {
            "string_agg_transfn": "8875a93cc25198f0",
            "string_agg_finalfn": "3b21f9693adb56ea",
        },
        "the state is made at the first value, its delimiter may be NULL",
        NoRowWith.on_no_values(0),
    ),
    RuleEntry(
        3545,
        "string_agg(bytea,bytea)",
        {
            "bytea_string_agg_transfn": "87b66a3844550988",
            "bytea_string_agg_finalfn": "2a2b5f63583665a9",
        },
        "the state is made at the first value, its delimiter may be NULL",
        NoRowWith.on_no_values(0),
    ),
    RuleEntry(
        3175,
        "json_agg(anyelement)",
        {
            "json_agg_transfn": "4206fcacb10f0c56",
            "json_agg_transfn_worker": "3fe7fce1702dfb4b",
            "json_agg_finalfn": "0738c39cfd1b7417",
        },
        _STATE_AT_FIRST_ROW,
        NoRowWith.on_no_row(),
    ),
    RuleEntry(
        6276,
        "json_agg_strict(anyelement)",
        {
            "json_agg_strict_transfn": "0552191d10094911",
            "json_agg_transfn_worker": "3fe7fce1702dfb4b",
            "json_agg_finalfn": "0738c39cfd1b7417",
        },
        _STATE_AT_FIRST_ROW + ", a NULL too: '[]' when all are",
        NoRowWith.on_no_row(),
    ),
    RuleEntry(
        3267,
        "jsonb_agg(anyelement)",
        {
            "jsonb_agg_transfn": "d3e876993d0377a6",
            "jsonb_agg_transfn_worker": "6c80fde4512e29b0",
            "jsonb_agg_finalfn": "5e14165a1434387e",
        },
        _STATE_AT_FIRST_ROW,
        NoRowWith.on_no_row(),
    ),
    RuleEntry(
        6284,
        "jsonb_agg_strict(anyelement)",
        {
            "jsonb_agg_strict_transfn": "8675b0cc85774c19",
            "jsonb_agg_transfn_worker": "6c80fde4512e29b0",
            "jsonb_agg_finalfn": "5e14165a1434387e",
        },
        _STATE_AT_FIRST_ROW + ", a NULL too",
        NoRowWith.on_no_row(),
    ),
    RuleEntry(
        3197,
        'json_object_agg("any","any")',
        {
            "json_object_agg_transfn": "9fa7dbdffad6f60c",
            "json_object_agg_transfn_worker": "62d63ce79e540edb",
            "json_object_agg_finalfn": "b621c62c357ba5cc",
        },
        _STATE_AT_FIRST_ROW + "; a NULL key raises",
        NoRowWith.on_no_row(),
    ),
    RuleEntry(
        6280,
        'json_object_agg_strict("any","any")',
        {
            "json_object_agg_strict_transfn": "7bfca4da6d4e4419",
            "json_object_agg_transfn_worker": "62d63ce79e540edb",
            "json_object_agg_finalfn": "b621c62c357ba5cc",
        },
        _STATE_AT_FIRST_ROW + "; a NULL key raises",
        NoRowWith.on_no_row(),
    ),
    RuleEntry(
        6281,
        'json_object_agg_unique("any","any")',
        {
            "json_object_agg_unique_transfn": "4c093d9854d8ef29",
            "json_object_agg_transfn_worker": "62d63ce79e540edb",
            "json_object_agg_finalfn": "b621c62c357ba5cc",
        },
        _STATE_AT_FIRST_ROW + "; a NULL key raises",
        NoRowWith.on_no_row(),
    ),
    RuleEntry(
        6282,
        'json_object_agg_unique_strict("any","any")',
        {
            "json_object_agg_unique_strict_transfn": "e304d1ab8cb6e8cd",
            "json_object_agg_transfn_worker": "62d63ce79e540edb",
            "json_object_agg_finalfn": "b621c62c357ba5cc",
        },
        _STATE_AT_FIRST_ROW + "; a NULL key raises",
        NoRowWith.on_no_row(),
    ),
    RuleEntry(
        3270,
        'jsonb_object_agg("any","any")',
        {
            "jsonb_object_agg_transfn": "d7d6c1b84ad5fcb0",
            "jsonb_object_agg_transfn_worker": "d07622276fd732b1",
            "jsonb_object_agg_finalfn": "ca1fd3a135ce00da",
        },
        _STATE_AT_FIRST_ROW + "; a NULL key raises",
        NoRowWith.on_no_row(),
    ),
    RuleEntry(
        6288,
        'jsonb_object_agg_strict("any","any")',
        {
            "jsonb_object_agg_strict_transfn": "b60bdd035d5019bb",
            "jsonb_object_agg_transfn_worker": "d07622276fd732b1",
            "jsonb_object_agg_finalfn": "ca1fd3a135ce00da",
        },
        _STATE_AT_FIRST_ROW + "; a NULL key raises",
        NoRowWith.on_no_row(),
    ),
    RuleEntry(
        6289,
        'jsonb_object_agg_unique("any","any")',
        {
            "jsonb_object_agg_unique_transfn": "2620cbb9248d20ce",
            "jsonb_object_agg_transfn_worker": "d07622276fd732b1",
            "jsonb_object_agg_finalfn": "ca1fd3a135ce00da",
        },
        _STATE_AT_FIRST_ROW + "; a NULL key raises",
        NoRowWith.on_no_row(),
    ),
    RuleEntry(
        6290,
        'jsonb_object_agg_unique_strict("any","any")',
        {
            "jsonb_object_agg_unique_strict_transfn": "a4e736dba8b77a30",
            "jsonb_object_agg_transfn_worker": "d07622276fd732b1",
            "jsonb_object_agg_finalfn": "ca1fd3a135ce00da",
        },
        _STATE_AT_FIRST_ROW + "; a NULL key raises",
        NoRowWith.on_no_row(),
    ),
)

# the window functions whose code returns NULL (the others are never NULL by the rules):
# lag(x), lag(x, n), lead's and nth_value stay maybe NULL, rightly (a row out of the
# partition or the frame)
WINDOW_FUNCTIONS: tuple[RuleEntry[WindowNull], ...] = (
    RuleEntry(
        3112,
        "first_value(anyelement)",
        {"window_first_value": "6556172b8a25c825"},
        "x on the frame's first row, NULL when it has none",
        WindowNull.FRAME_ROW,
    ),
    RuleEntry(
        3113,
        "last_value(anyelement)",
        {"window_last_value": "6539e18d102d26ad"},
        "x on the frame's last row, NULL when it has none",
        WindowNull.FRAME_ROW,
    ),
    RuleEntry(
        3105,
        "ntile(integer)",
        {"window_ntile": "38b99af310e1f35a"},
        "NULL while the partition's rows read so far have n NULL",
        WindowNull.PARTITION_ROW,
    ),
    RuleEntry(
        3108,
        "lag(anycompatible,integer,anycompatible)",
        {
            "window_lag_with_offset_and_default": "575170eab58f64c2",
            "leadlag_common": "057dcfe26ace31bd",
        },
        "x on the row n before, d outside the partition, NULL on a NULL n",
        WindowNull.ROW_OR_DEFAULT,
    ),
    RuleEntry(
        3111,
        "lead(anycompatible,integer,anycompatible)",
        {
            "window_lead_with_offset_and_default": "f12aed68f4aa7135",
            "leadlag_common": "057dcfe26ace31bd",
        },
        "x on the row n after, d outside the partition, NULL on a NULL n",
        WindowNull.ROW_OR_DEFAULT,
    ),
)

FETCH_STRICT: tuple[Entry, ...] = (
    Entry(
        6179,
        "array_subscript_handler(internal)",
        {
            "array_subscript_handler": "f3e25658e315b000",
            "array_exec_setup": "93361108409f4a37",
            "array_subscript_check_subscripts": "83922be5f4ead9aa",
        },
        "fetch_strict = true; its exec_setup's check_subscripts: NULL on a NULL subscript",
    ),
    Entry(
        6180,
        "raw_array_subscript_handler(internal)",
        {
            "raw_array_subscript_handler": "5c78d21b9cebf29e",
            "array_exec_setup": "93361108409f4a37",
            "array_subscript_check_subscripts": "83922be5f4ead9aa",
        },
        "fetch_strict = true; its exec_setup's check_subscripts: NULL on a NULL subscript",
    ),
    Entry(
        6098,
        "jsonb_subscript_handler(internal)",
        {
            "jsonb_subscript_handler": "2ecb9ab5371372fe",
            "jsonb_exec_setup": "6e4130b5a6d73639",
            "jsonb_subscript_check_subscripts": "6b7de93dccea70cf",
        },
        "fetch_strict = true; its exec_setup's check_subscripts: NULL on a NULL subscript",
    ),
)

# a set-returning function the generator can't read: its rows in a tuplestore, or of a row type
_JSONB_EACH = {"each_worker_jsonb": "48ec01792bf34705"}
_JSON_EACH = {
    "each_worker": "45a0ca024784cb31",
    "each_object_field_end": "63a614735138c3b5",
}
_TEXT_MODE = (
    "the worker sets a NULL only in text mode, where a JSON null is an SQL NULL"
)
SET_RETURNING: tuple[RuleEntry[SRFNull], ...] = (
    RuleEntry(
        3208,
        "jsonb_each(jsonb)",
        {"jsonb_each": "4a64256f8b762258", **_JSONB_EACH},
        f"{_TEXT_MODE}: a key, its value as jsonb (a JSON null too)",
        SRFNull.never_at(0, 1),
    ),
    RuleEntry(
        3932,
        "jsonb_each_text(jsonb)",
        {"jsonb_each_text": "2f553403fe8c433e", **_JSONB_EACH},
        f"{_TEXT_MODE}: a key, its value's text NULL on a JSON null",
        SRFNull.never_at(0),
    ),
    RuleEntry(
        3958,
        "json_each(json)",
        {"json_each": "15b44225ee3c2e90", **_JSON_EACH},
        f"{_TEXT_MODE} (normalize_results): a key, its value as json",
        SRFNull.never_at(0, 1),
    ),
    RuleEntry(
        3959,
        "json_each_text(json)",
        {"json_each_text": "f9d428b39a2723ba", **_JSON_EACH},
        f"{_TEXT_MODE} (normalize_results): a key, its value's text NULL on a JSON null",
        SRFNull.never_at(0),
    ),
    RuleEntry(
        3219,
        "jsonb_array_elements(jsonb)",
        {
            "jsonb_array_elements": "840510f38665d6d9",
            "elements_worker_jsonb": "bdba4a4a2dd87eac",
        },
        f"{_TEXT_MODE}: each element as jsonb (a JSON null too)",
        SRFNull.never_at(0),
    ),
    RuleEntry(
        3955,
        "json_array_elements(json)",
        {
            "json_array_elements": "65cdef872f2039bc",
            "elements_worker": "6e63a8e1aff2326f",
            "elements_array_element_end": "2450212fe94162ef",
        },
        f"{_TEXT_MODE} (normalize_results): each element as json",
        SRFNull.never_at(0),
    ),
    RuleEntry(
        1686,
        "pg_get_keywords()",
        {"pg_get_keywords": "28c0a028767254b9"},
        "a NULL catcode and catdesc in a case that shouldn't be possible; the word, "
        "barelabel and baredesc always set",
        SRFNull.never_at(0, 2, 4),
    ),
    RuleEntry(
        3322,
        "unnest(tsvector)",
        {"tsvector_unnest": "3a43b439b0210b2e"},
        "the lexeme always set; positions and weights NULL on a stripped tsvector",
        SRFNull.never_at(0),
    ),
)
