from __future__ import annotations

from typing import Literal

from msgspec import Struct

from .enums import (
    BoolTestType,
    CmdType,
    GroupingSetKind,
    JoinType,
    NullTestType,
    ParamKind,
    RTEKind,
    SetOperation,
    SQLValueFunctionOp,
    SubLinkType,
)

type Oid = int


class Node(
    Struct, frozen=True, forbid_unknown_fields=True, tag=str.upper, tag_field="@"
): ...


type Expr = (
    Var
    | Const
    | Param
    | Aggref
    | GroupingFunc
    | WindowFunc
    | MergeSupportFunc
    | SubscriptingRef
    | FuncExpr
    | NamedArgExpr
    | OpExpr
    | DistinctExpr
    | NullIfExpr
    | ScalarArrayOpExpr
    | BoolExpr
    | SubLink
    | FieldSelect
    | FieldStore
    | RelabelType
    | CoerceViaIO
    | ArrayCoerceExpr
    | ConvertRowtypeExpr
    | CollateExpr
    | CaseExpr
    | CaseWhen
    | CaseTestExpr
    | ArrayExpr
    | RowExpr
    | RowCompareExpr
    | CoalesceExpr
    | MinMaxExpr
    | SQLValueFunction
    | XmlExpr
    | JsonValueExpr
    | JsonConstructorExpr
    | JsonIsPredicate
    | JsonExpr
    | NullTest
    | BooleanTest
    | CoerceToDomain
    | CurrentOfExpr
    | NextValueExpr
    | InferenceElem
    | ReturningExpr
    | TargetEntry
)


# ╔══════════════════════════════════════╗
# ║          primnodes.h                 ║
# ╚══════════════════════════════════════╝


class Alias(Node, frozen=True):
    """a name a FROM item goes by, and its columns' names: `users AS u (a, b)`; the
    range table's eref holds every item's, aliased or not"""

    aliasname: str | None
    colnames: tuple[str, ...] | None


class TableFunc(Node, frozen=True):
    """the table function of an XMLTABLE or a JSON_TABLE in FROM: its document, its row
    expression, its columns"""

    functype: int
    ns_uris: tuple[Expr, ...] | None
    ns_names: tuple[str, ...] | None
    docexpr: Expr | None
    rowexpr: Expr | None
    colnames: tuple[str, ...] | None
    coltypes: tuple[Oid, ...] | None
    coltypmods: tuple[int, ...] | None
    colcollations: tuple[Oid, ...] | None
    colexprs: tuple[Expr | None, ...] | None
    coldefexprs: tuple[Expr | None, ...] | None
    colvalexprs: tuple[Expr, ...] | None
    passingvalexprs: tuple[Expr, ...] | None
    notnulls: frozenset[int]
    plan: JsonTablePlan | None  # a JSON_TABLE's; an XMLTABLE has none
    ordinalitycol: int
    location: int


class Var(Node, frozen=True):
    """
    a column of a FROM item, or the item's whole row. `u.name` in `SELECT u.name FROM users
    u` is varno 1 (u is the range table's item 1) and varattno 2 (name is users' column 2,
    by attnum: a dropped column keeps its number); varattno 0 is the whole row, below 0 a
    system column. varlevelsup counts the queries up to the one whose item it reads: 0
    this one, 1 the query around (a correlated subquery)
    """

    varno: int
    varattno: int
    vartype: Oid
    vartypmod: int
    varcollid: Oid
    varnullingrels: frozenset[int]  # the outer joins (their rtindex) that may null it
    varlevelsup: int
    varreturningtype: int  # RETURNING old.x or new.x (18)
    varnosyn: int  # where it was written: the item and column as named in the text
    varattnosyn: int
    location: int


class Const(Node, frozen=True):
    """
    a constant of type consttype: `1`, `'a'::text`, `NULL::int`; a string PostgreSQL left
    untyped ('a' where nothing decides its type) is of type unknown. constvalue is its
    value's bytes as PostgreSQL holds it (a by-value type's 8 bytes of a Datum), None when
    constisnull
    """

    consttype: Oid
    consttypmod: int
    constcollid: Oid
    constlen: int
    constbyval: bool
    constisnull: bool
    location: int
    constvalue: bytes | None


class Param(Node, frozen=True):
    """a parameter: the statement's $1 (PARAM_EXTERN), or in x op ANY (SELECT ...)'s test
    the subquery's column (PARAM_SUBLINK); its type is analysis's, as the prepare's"""

    paramkind: ParamKind
    paramid: int
    paramtype: Oid
    paramtypmod: int
    paramcollid: Oid
    location: int


class Aggref(Node, frozen=True):
    """an aggregate's call: `count(*)`, `sum(x) FILTER (WHERE ...)`; agglevelsup is the
    query it aggregates over, counted up as a Var's levels"""

    aggfnoid: Oid
    aggtype: Oid
    aggcollid: Oid
    inputcollid: Oid
    aggtranstype: Oid
    aggargtypes: tuple[Oid, ...] | None
    aggdirectargs: tuple[Expr, ...] | None
    args: tuple[TargetEntry, ...] | None
    aggorder: tuple[SortGroupClause, ...] | None
    aggdistinct: tuple[SortGroupClause, ...] | None
    aggfilter: Expr | None
    aggstar: bool
    aggvariadic: bool
    aggkind: str | None
    aggpresorted: bool
    agglevelsup: int
    aggsplit: int
    aggno: int
    aggtransno: int
    location: int


class GroupingFunc(Node, frozen=True):
    """GROUPING(a, b): which of its arguments the current grouping set leaves out"""

    args: tuple[Expr, ...] | None
    refs: tuple[int, ...] | None
    cols: tuple[int, ...] | None
    agglevelsup: int
    location: int


class WindowFunc(Node, frozen=True):
    """a window function's call: `row_number() OVER w`, `sum(x) OVER (...)`"""

    winfnoid: Oid
    wintype: Oid
    wincollid: Oid
    inputcollid: Oid
    args: tuple[Expr, ...] | None
    aggfilter: Expr | None
    runCondition: tuple[Expr, ...] | None
    winref: int
    winstar: bool
    winagg: bool
    location: int


class MergeSupportFunc(Node, frozen=True):
    """merge_action() in a MERGE's RETURNING"""

    msftype: Oid
    msfcollid: Oid
    location: int


class SubscriptingRef(Node, frozen=True):
    """a subscript: `a[1]`, `a[1:2]`, `j['key']`; with refassgnexpr, an assignment to it
    (UPDATE ... SET a[1] = ...)"""

    refcontainertype: Oid
    refelemtype: Oid
    refrestype: Oid
    reftypmod: int
    refcollid: Oid
    refupperindexpr: tuple[Expr | None, ...] | None
    reflowerindexpr: tuple[Expr | None, ...] | None
    refexpr: Expr
    refassgnexpr: Expr | None


class FuncExpr(Node, frozen=True):
    """a function's call, by the function's id: `lower(x)`, or a cast that runs a function
    (funcformat COERCE_EXPLICIT_CAST for `x::int8`, COERCE_IMPLICIT_CAST for one PostgreSQL
    adds)"""

    funcid: Oid
    funcresulttype: Oid
    funcretset: bool
    funcvariadic: bool
    funcformat: int
    funccollid: Oid
    inputcollid: Oid
    args: tuple[Expr, ...] | None
    location: int


class NamedArgExpr(Node, frozen=True):
    """an argument given by name: `f(x => 1)`"""

    arg: Expr
    name: str | None
    argnumber: int
    location: int


class OpExpr(Node, frozen=True):
    """an operator's call, by the operator's id: `a + b`, `a = b`, `-a`"""

    opno: Oid
    opfuncid: Oid
    opresulttype: Oid
    opretset: bool
    opcollid: Oid
    inputcollid: Oid
    args: tuple[Expr, ...] | None
    location: int


class DistinctExpr(Node, frozen=True):
    """`a IS DISTINCT FROM b`, an OpExpr of its = operator (IS NOT DISTINCT FROM is a NOT
    of it; against a NULL constant, a NullTest)"""

    opno: Oid
    opfuncid: Oid
    opresulttype: Oid
    opretset: bool
    opcollid: Oid
    inputcollid: Oid
    args: tuple[Expr, ...] | None
    location: int


class NullIfExpr(Node, frozen=True):
    """`NULLIF(a, b)`, an OpExpr of its = operator"""

    opno: Oid
    opfuncid: Oid
    opresulttype: Oid
    opretset: bool
    opcollid: Oid
    inputcollid: Oid
    args: tuple[Expr, ...] | None
    location: int


class ScalarArrayOpExpr(Node, frozen=True):
    """`x op ANY (array)` (useOr) or `x op ALL (array)`; `x IN (1, 2)` is `x = ANY
    (ARRAY[1, 2])`, `x NOT IN (1, 2)` is `x <> ALL (...)`"""

    opno: Oid
    opfuncid: Oid
    hashfuncid: Oid
    negfuncid: Oid
    useOr: bool
    inputcollid: Oid
    args: tuple[Expr, ...] | None
    location: int


class BoolExpr(Node, frozen=True):
    """AND, OR (any number of arguments) and NOT (one), written as the words and, or,
    not; `a BETWEEN x AND y` is an AND of two comparisons"""

    boolop: Literal["and", "or", "not"]
    args: tuple[Expr, ...] | None
    location: int


class SubLink(Node, frozen=True):
    """
    a subquery in an expression: `EXISTS (SELECT ...)`, `(SELECT ...)`, `ARRAY(SELECT ...)`,
    `x IN (SELECT ...)` (subLinkType). For x op ANY / ALL (SELECT ...), testexpr is the
    comparison, each of the subquery's columns in it a Param (PARAM_SUBLINK): `x = $1`
    """

    subLinkType: SubLinkType
    subLinkId: int
    testexpr: Expr | None
    operName: tuple[str, ...] | None
    subselect: Query
    location: int


class FieldSelect(Node, frozen=True):
    """`(c).f`: a field of a composite value, by its number in the type (fieldnum, the
    attnum: a dropped attribute keeps its number)"""

    arg: Expr
    fieldnum: int
    resulttype: Oid
    resulttypmod: int
    resultcollid: Oid


class FieldStore(Node, frozen=True):
    """an assignment to fields of a composite value: UPDATE ... SET c.f = ..."""

    arg: Expr
    newvals: tuple[Expr, ...] | None
    fieldnums: tuple[int, ...] | None
    resulttype: Oid


class RelabelType(Node, frozen=True):
    """a cast that runs nothing: a type binary compatible with arg's (varchar to text), a
    domain's base type"""

    arg: Expr
    resulttype: Oid
    resulttypmod: int
    resultcollid: Oid
    relabelformat: int
    location: int


class CoerceViaIO(Node, frozen=True):
    """a cast through text: arg's output function, then the type's input function"""

    arg: Expr
    resulttype: Oid
    resultcollid: Oid
    coerceformat: int
    location: int


class ArrayCoerceExpr(Node, frozen=True):
    """a cast of an array: elemexpr casts each element (a CaseTestExpr standing for it)"""

    arg: Expr
    elemexpr: Expr
    resulttype: Oid
    resulttypmod: int
    resultcollid: Oid
    coerceformat: int
    location: int


class ConvertRowtypeExpr(Node, frozen=True):
    """a child table's row cast to its parent's row type"""

    arg: Expr
    resulttype: Oid
    convertformat: int
    location: int


class CollateExpr(Node, frozen=True):
    """`x COLLATE "C"`"""

    arg: Expr
    collOid: Oid
    location: int


class CaseExpr(Node, frozen=True):
    """
    `CASE WHEN c THEN r ... ELSE d END`; defresult is always there (a NULL constant
    without ELSE). `CASE x WHEN v THEN r` has arg x, and each WHEN's expr compares it to v
    with =, x read there as a CaseTestExpr: `CaseTestExpr = v`
    """

    casetype: Oid
    casecollid: Oid
    arg: Expr | None
    args: tuple[CaseWhen, ...] | None
    defresult: Expr
    location: int


class CaseWhen(Node, frozen=True):
    """one WHEN expr THEN result of a CaseExpr"""

    expr: Expr
    result: Expr
    location: int


class CaseTestExpr(Node, frozen=True):
    """the value a CASE x tests (CASE x WHEN v), or an array's element an
    ArrayCoerceExpr casts"""

    typeId: Oid
    typeMod: int
    collation: Oid


class ArrayExpr(Node, frozen=True):
    """`ARRAY[a, b]`; multidims when its elements are arrays themselves (ARRAY[[1], [2]])"""

    array_typeid: Oid
    array_collid: Oid
    element_typeid: Oid
    elements: tuple[Expr, ...] | None
    multidims: bool
    list_start: int
    list_end: int
    location: int


class RowExpr(Node, frozen=True):
    """`ROW(a, b)`, `(a, b)`, or a whole row expanded; row_typeid is RECORD unless it is of
    a composite type (`ROW(a, b)::pair`): then a dropped attribute of the type has a NULL
    constant in args, and colnames is set"""

    args: tuple[Expr, ...] | None
    row_typeid: Oid
    row_format: int
    colnames: tuple[str, ...] | None
    location: int


class RowCompareExpr(Node, frozen=True):
    """`(a, b) < (c, d)`, compared pair by pair: the first unequal pair decides (= and <>
    on rows are an AND or OR of comparisons instead)"""

    cmptype: int
    opnos: tuple[Oid, ...] | None
    opfamilies: tuple[Oid, ...] | None
    inputcollids: tuple[Oid, ...] | None
    largs: tuple[Expr, ...] | None
    rargs: tuple[Expr, ...] | None


class CoalesceExpr(Node, frozen=True):
    """`COALESCE(a, b)`: its arguments cast to its type already"""

    coalescetype: Oid
    coalescecollid: Oid
    args: tuple[Expr, ...] | None
    location: int


class MinMaxExpr(Node, frozen=True):
    """`GREATEST(a, b)`, `LEAST(a, b)` (op)"""

    minmaxtype: Oid
    minmaxcollid: Oid
    inputcollid: Oid
    op: int
    args: tuple[Expr, ...] | None
    location: int


class SQLValueFunction(Node, frozen=True):
    """`CURRENT_DATE`, `CURRENT_TIMESTAMP(3)`, `CURRENT_USER`... (op), of type type"""

    op: SQLValueFunctionOp
    type: Oid
    typmod: int
    location: int


class XmlExpr(Node, frozen=True):
    """an XML function: `xmlelement(...)`, `xmlforest(...)`, `x IS DOCUMENT`... (op)"""

    op: int
    name: str | None
    named_args: tuple[Expr, ...] | None
    arg_names: tuple[str, ...] | None
    args: tuple[Expr, ...] | None
    xmloption: int
    indent: bool
    type: Oid
    typmod: int
    location: int


class JsonFormat(Node, frozen=True):
    """a JSON format clause: `FORMAT JSON [ENCODING UTF8]`"""

    format_type: int
    encoding: int
    location: int


class JsonReturning(Node, frozen=True):
    """a JSON function's RETURNING clause: its type and format"""

    format: JsonFormat | None
    typid: Oid
    typmod: int


class JsonValueExpr(Node, frozen=True):
    """a JSON function's input: the expression as written, and as converted to its format"""

    raw_expr: Expr | None
    formatted_expr: Expr | None
    format: JsonFormat | None


class JsonConstructorExpr(Node, frozen=True):
    """`JSON_OBJECT(...)`, `JSON_ARRAY(...)`, `JSON_OBJECTAGG(...)`, `JSON(...)`... (type)"""

    type: int
    args: tuple[Expr, ...] | None
    func: Expr | None
    coercion: Expr | None
    returning: JsonReturning | None
    absent_on_null: bool
    unique: bool
    location: int


class JsonIsPredicate(Node, frozen=True):
    """`x IS JSON [OBJECT | ARRAY | SCALAR] [WITH UNIQUE KEYS]`"""

    expr: Expr | None
    format: JsonFormat | None
    item_type: int
    unique_keys: bool
    location: int


class JsonBehavior(Node, frozen=True):
    """a JSON function's ON EMPTY or ON ERROR: NULL, ERROR, DEFAULT expr... (btype)"""

    btype: int
    expr: Expr | None
    coerce: bool
    location: int


class JsonExpr(Node, frozen=True):
    """`JSON_VALUE(...)`, `JSON_QUERY(...)`, `JSON_EXISTS(...)`, or a JSON_TABLE's column
    (op)"""

    op: int
    column_name: str | None
    formatted_expr: Expr | None
    format: JsonFormat | None
    path_spec: Expr | None
    returning: JsonReturning | None
    passing_names: tuple[str, ...] | None
    passing_values: tuple[Expr, ...] | None
    on_empty: JsonBehavior | None
    on_error: JsonBehavior | None
    use_io_coercion: bool
    use_json_coercion: bool
    wrapper: int
    omit_quotes: bool
    collation: Oid
    location: int


class JsonTablePath(Node, frozen=True):
    """a JSON_TABLE's path: its value (a constant) and its name"""

    value: Const | None
    name: str | None


# a JSON_TABLE's plan: one of the two below
type JsonTablePlan = JsonTablePathScan | JsonTableSiblingJoin


class JsonTablePathScan(Node, frozen=True):
    """a JSON_TABLE's scan of a path, its NESTED columns' scans as child"""

    path: JsonTablePath | None
    errorOnError: bool
    child: JsonTablePlan | None
    colMin: int
    colMax: int


class JsonTableSiblingJoin(Node, frozen=True):
    """two of a JSON_TABLE's NESTED paths at the same level, joined"""

    lplan: JsonTablePlan | None
    rplan: JsonTablePlan | None


class NullTest(Node, frozen=True):
    """`x IS [NOT] NULL` (nulltesttype); argisrow when x is a row, its fields tested then:
    ROW(1, NULL) is neither NULL nor NOT NULL"""

    arg: Expr
    nulltesttype: NullTestType
    argisrow: bool
    location: int


class BooleanTest(Node, frozen=True):
    """`x IS [NOT] TRUE`, `FALSE`, `UNKNOWN` (booltesttype)"""

    arg: Expr
    booltesttype: BoolTestType
    location: int


class MergeAction(Node, frozen=True):
    """one WHEN [NOT] MATCHED ... THEN of a MERGE"""

    matchKind: int
    commandType: CmdType
    override: int
    qual: Expr | None
    targetList: tuple[TargetEntry, ...] | None
    updateColnos: tuple[int, ...] | None


class CoerceToDomain(Node, frozen=True):
    """a cast to a domain, whose constraints it checks"""

    arg: Expr
    resulttype: Oid
    resulttypmod: int
    resultcollid: Oid
    coercionformat: int
    location: int


class CurrentOfExpr(Node, frozen=True):
    """`WHERE CURRENT OF cursor` in an UPDATE or a DELETE"""

    cvarno: int
    cursor_name: str | None
    cursor_param: int


class NextValueExpr(Node, frozen=True):
    """the next value of an identity column's sequence, which the rewriter puts in an
    INSERT"""

    seqid: Oid
    typeId: Oid


class InferenceElem(Node, frozen=True):
    """a column or expression of an ON CONFLICT (...)'s target"""

    expr: Expr | None
    infercollid: Oid
    inferopclass: Oid


class ReturningExpr(Node, frozen=True):
    """a RETURNING old.x or new.x read through a view the rewriter replaced (18)"""

    retlevelsup: int
    retold: bool
    retexpr: Expr


class TargetEntry(Node, frozen=True):
    """
    one entry of a select list, or of an INSERT's or UPDATE's target list: the expression,
    its position (resno), its name; resjunk for the entries PostgreSQL adds and the
    statement doesn't return (an ORDER BY's expression not in the select list)
    """

    expr: Expr
    resno: int
    resname: str | None
    ressortgroupref: int
    resorigtbl: Oid
    resorigcol: int
    resjunk: bool


class RangeTblRef(Node, frozen=True):
    """a FROM item, by its index in the query's range table (rtindex, from 1)"""

    rtindex: int


class JoinExpr(Node, frozen=True):
    """
    `l JOIN r ON quals` (jointype), `l JOIN r USING (...)`, `l NATURAL JOIN r`; the join
    is a FROM item of its own (rtindex: an RTE_JOIN, whose columns are the join's). JOIN
    binds tighter than the comma: `a, b JOIN c` is a, then (b JOIN c)
    """

    jointype: JoinType
    isNatural: bool
    larg: JoinExpr | RangeTblRef
    rarg: JoinExpr | RangeTblRef
    usingClause: tuple[str, ...] | None
    join_using_alias: Alias | None
    quals: Expr | None
    alias: Alias | None
    rtindex: int


class FromExpr(Node, frozen=True):
    """a query's FROM items (their order the FROM's) and its WHERE (quals)"""

    fromlist: tuple[JoinExpr | RangeTblRef, ...] | None
    quals: Expr | None


class OnConflictExpr(Node, frozen=True):
    """an INSERT's ON CONFLICT: its target, DO NOTHING or DO UPDATE SET ... WHERE ..."""

    action: int
    arbiterElems: tuple[InferenceElem, ...] | None
    arbiterWhere: Expr | None
    constraint: Oid
    onConflictSet: tuple[TargetEntry, ...] | None
    onConflictWhere: Expr | None
    exclRelIndex: int
    exclRelTlist: tuple[TargetEntry, ...] | None


# ╔══════════════════════════════════════╗
# ║          parsenodes.h                ║
# ╚══════════════════════════════════════╝


class Query(Node, frozen=True):
    """
    a query: a SELECT, an INSERT, an UPDATE, a DELETE, a MERGE (commandType), at the top or
    in a subquery, a WITH query, a view the rewriter expanded. Its FROM items are its range
    table (rtable, numbered from 1), how they join is its jointree, its result its
    targetList; a set operation's arms are subqueries of its range table, setOperations
    says how they combine
    """

    commandType: CmdType
    querySource: int
    canSetTag: bool  # the statement's own query, whose result is the statement's
    utilityStmt: None  # a utility statement's: the extension gives none
    resultRelation: int
    hasAggs: bool
    hasWindowFuncs: bool
    hasTargetSRFs: bool
    hasSubLinks: bool
    hasDistinctOn: bool
    hasRecursive: bool
    hasModifyingCTE: bool
    hasForUpdate: bool
    hasRowSecurity: bool
    hasGroupRTE: bool
    isReturn: bool
    cteList: tuple[CommonTableExpr, ...] | None
    rtable: tuple[RangeTblEntry, ...] | None
    rteperminfos: tuple[RTEPermissionInfo, ...] | None
    jointree: FromExpr | None
    mergeActionList: tuple[MergeAction, ...] | None
    mergeTargetRelation: int
    mergeJoinCondition: Expr | None
    targetList: tuple[TargetEntry, ...] | None
    override: int
    onConflict: OnConflictExpr | None
    returningOldAlias: str | None
    returningNewAlias: str | None
    returningList: tuple[TargetEntry, ...] | None
    groupClause: tuple[SortGroupClause, ...] | None
    groupDistinct: bool
    groupingSets: tuple[GroupingSet, ...] | None
    havingQual: Expr | None
    windowClause: tuple[WindowClause, ...] | None
    distinctClause: tuple[SortGroupClause, ...] | None
    sortClause: tuple[SortGroupClause, ...] | None
    limitOffset: Expr | None
    limitCount: Expr | None
    limitOption: int
    rowMarks: tuple[RowMarkClause, ...] | None
    setOperations: SetOperationStmt | None
    constraintDeps: tuple[Oid, ...] | None
    withCheckOptions: tuple[WithCheckOption, ...] | None
    stmt_location: int
    stmt_len: int


class RangeTblEntry(Node, frozen=True):
    """
    a FROM item of a query's range table: a table, a subquery, a join's columns, VALUES, a
    WITH query, a function... (rtekind). PostgreSQL writes the fields of its kind only:
    the others are None. A view the rewriter expanded is an RTE_SUBQUERY whose relid is
    the view's; eref names the item and its columns (an RTE_JOIN's: the join's columns)
    """

    alias: Alias | None
    eref: Alias
    rtekind: RTEKind
    lateral: bool
    inFromCl: bool
    securityQuals: tuple[Expr, ...] | None  # row-level security's filters, the role's
    # RTE_RELATION (and RTE_SUBQUERY for a view: relid to perminfoindex)
    relid: Oid | None = None
    inh: bool | None = None
    relkind: str | None = None
    rellockmode: int | None = None
    perminfoindex: int | None = None
    tablesample: TableSampleClause | None = None
    # RTE_SUBQUERY
    subquery: Query | None = None
    security_barrier: bool | None = None
    # RTE_JOIN: each column of the join, what it reads (NULL for a dropped column)
    jointype: JoinType | None = None
    joinmergedcols: int | None = None
    joinaliasvars: tuple[Expr | None, ...] | None = None
    joinleftcols: tuple[int, ...] | None = None
    joinrightcols: tuple[int, ...] | None = None
    join_using_alias: Alias | None = None
    # RTE_FUNCTION
    functions: tuple[RangeTblFunction, ...] | None = None
    funcordinality: bool | None = None
    # RTE_TABLEFUNC
    tablefunc: TableFunc | None = None
    # RTE_VALUES: its rows, and each column's type over all of them
    values_lists: tuple[tuple[Expr, ...], ...] | None = None
    # RTE_CTE: the WITH query of the query ctelevelsup levels up, by its name
    ctename: str | None = None
    ctelevelsup: int | None = None
    self_reference: bool | None = None
    # RTE_VALUES, RTE_CTE, RTE_NAMEDTUPLESTORE
    coltypes: tuple[Oid, ...] | None = None
    coltypmods: tuple[int, ...] | None = None
    colcollations: tuple[Oid, ...] | None = None
    # RTE_NAMEDTUPLESTORE
    enrname: str | None = None
    enrtuples: float | None = None
    # RTE_GROUP: the grouped expressions, read as this item's columns above the grouping
    groupexprs: tuple[Expr, ...] | None = None


class RTEPermissionInfo(Node, frozen=True):
    """the privileges a query needs on a table, and its columns read and written"""

    relid: Oid
    inh: bool
    requiredPerms: int
    checkAsUser: Oid
    selectedCols: frozenset[int]
    insertedCols: frozenset[int]
    updatedCols: frozenset[int]


class RangeTblFunction(Node, frozen=True):
    """one function of an RTE_FUNCTION: `FROM f(x)`, `FROM ROWS FROM (f(x), g(y))`"""

    funcexpr: Expr | None
    funccolcount: int
    funccolnames: tuple[str, ...] | None
    funccoltypes: tuple[Oid, ...] | None
    funccoltypmods: tuple[int, ...] | None
    funccolcollations: tuple[Oid, ...] | None
    funcparams: frozenset[int]


class TableSampleClause(Node, frozen=True):
    """`TABLESAMPLE method (args) REPEATABLE (seed)`"""

    tsmhandler: Oid
    args: tuple[Expr, ...] | None
    repeatable: Expr | None


class WithCheckOption(Node, frozen=True):
    """a check the rewriter adds to an INSERT or UPDATE: a view's WITH CHECK OPTION, a
    row-level security policy's"""

    kind: int
    relname: str | None
    polname: str | None
    qual: Expr | None
    cascaded: bool


class SortGroupClause(Node, frozen=True):
    """an ORDER BY, GROUP BY or DISTINCT item: the target list entry it sorts or groups
    (tleSortGroupRef, the entry's ressortgroupref) and how"""

    tleSortGroupRef: int
    eqop: Oid
    sortop: Oid
    reverse_sort: bool
    nulls_first: bool
    hashable: bool


class GroupingSet(Node, frozen=True):
    """`ROLLUP (...)`, `CUBE (...)`, `GROUPING SETS (...)`; `()` is GROUPING_SET_EMPTY"""

    kind: GroupingSetKind
    # a simple set's ressortgrouprefs, (i 1 2); a ROLLUP's, CUBE's or SETS' sets
    content: tuple[int | GroupingSet, ...] | None
    location: int


class WindowClause(Node, frozen=True):
    """a window: `OVER (PARTITION BY ... ORDER BY ... frame)`, or WINDOW w AS (...)"""

    name: str | None
    refname: str | None
    partitionClause: tuple[SortGroupClause, ...] | None
    orderClause: tuple[SortGroupClause, ...] | None
    frameOptions: int
    startOffset: Expr | None
    endOffset: Expr | None
    startInRangeFunc: Oid
    endInRangeFunc: Oid
    inRangeColl: Oid
    inRangeAsc: bool
    inRangeNullsFirst: bool
    winref: int
    copiedOrder: bool


class RowMarkClause(Node, frozen=True):
    """`FOR UPDATE`, `FOR SHARE`... on a FROM item (rti)"""

    rti: int
    strength: int
    waitPolicy: int
    pushedDown: bool


class CTESearchClause(Node, frozen=True):
    """a recursive WITH query's `SEARCH DEPTH | BREADTH FIRST BY ... SET col`"""

    search_col_list: tuple[str, ...] | None
    search_breadth_first: bool
    search_seq_column: str | None
    location: int


class CTECycleClause(Node, frozen=True):
    """a recursive WITH query's `CYCLE ... SET mark USING path`"""

    cycle_col_list: tuple[str, ...] | None
    cycle_mark_column: str | None
    cycle_mark_value: Expr | None
    cycle_mark_default: Expr | None
    cycle_path_column: str | None
    location: int
    cycle_mark_type: Oid
    cycle_mark_typmod: int
    cycle_mark_collation: Oid
    cycle_mark_neop: Oid


class CommonTableExpr(Node, frozen=True):
    """a WITH query: its name, its query (ctequery), its columns' names and types"""

    ctename: str | None
    aliascolnames: tuple[str, ...] | None
    ctematerialized: int
    ctequery: Query
    search_clause: CTESearchClause | None
    cycle_clause: CTECycleClause | None
    location: int
    cterecursive: bool
    cterefcount: int
    ctecolnames: tuple[str, ...] | None
    ctecoltypes: tuple[Oid, ...] | None
    ctecoltypmods: tuple[int, ...] | None
    ctecolcollations: tuple[Oid, ...] | None


class SetOperationStmt(Node, frozen=True):
    """
    `l UNION [ALL] r`, INTERSECT, EXCEPT (op, all): each arm another set operation or a
    subquery of the query's range table (a RangeTblRef); colTypes are the result's column
    types, each arm's cast to them
    """

    op: SetOperation
    all: bool
    larg: SetOperationStmt | RangeTblRef
    rarg: SetOperationStmt | RangeTblRef
    colTypes: tuple[Oid, ...] | None
    colTypmods: tuple[int, ...] | None
    colCollations: tuple[Oid, ...] | None
    groupClauses: tuple[SortGroupClause, ...] | None
