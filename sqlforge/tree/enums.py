from __future__ import annotations

from enum import IntEnum, IntFlag


class CmdType(IntEnum):
    """the kind of statement a query is (Query.commandType)"""

    CMD_UNKNOWN = 0
    CMD_SELECT = 1
    CMD_UPDATE = 2
    CMD_INSERT = 3
    CMD_DELETE = 4
    CMD_MERGE = 5
    CMD_UTILITY = 6
    CMD_NOTHING = 7  # a rule's DO INSTEAD NOTHING


class JoinType(IntEnum):
    """a join's kind (JoinExpr.jointype); the planner's kinds from JOIN_SEMI on"""

    JOIN_INNER = 0
    JOIN_LEFT = 1
    JOIN_FULL = 2
    JOIN_RIGHT = 3
    JOIN_SEMI = 4
    JOIN_ANTI = 5
    JOIN_RIGHT_SEMI = 6
    JOIN_RIGHT_ANTI = 7
    JOIN_UNIQUE_OUTER = 8
    JOIN_UNIQUE_INNER = 9


class RTEKind(IntEnum):
    """what a FROM item is (RangeTblEntry.rtekind)"""

    RTE_RELATION = 0  # a table, a materialized view
    RTE_SUBQUERY = 1  # a subquery, or a view the rewriter expanded (its relid is set)
    RTE_JOIN = 2  # a join's columns
    RTE_FUNCTION = 3  # a function in FROM
    RTE_TABLEFUNC = 4  # XMLTABLE, JSON_TABLE
    RTE_VALUES = 5  # VALUES (...), (...)
    RTE_CTE = 6  # a WITH query
    RTE_NAMEDTUPLESTORE = 7  # a trigger's transition table
    RTE_RESULT = 8  # the planner's
    RTE_GROUP = 9  # the grouped expressions of a GROUP BY


class SetOperation(IntEnum):
    """UNION, INTERSECT or EXCEPT (SetOperationStmt.op)"""

    SETOP_NONE = 0
    SETOP_UNION = 1
    SETOP_INTERSECT = 2
    SETOP_EXCEPT = 3


class NullTestType(IntEnum):
    """IS NULL or IS NOT NULL (NullTest.nulltesttype)"""

    IS_NULL = 0
    IS_NOT_NULL = 1


class BoolTestType(IntEnum):
    """IS [NOT] TRUE, FALSE or UNKNOWN (BooleanTest.booltesttype)"""

    IS_TRUE = 0
    IS_NOT_TRUE = 1
    IS_FALSE = 2
    IS_NOT_FALSE = 3
    IS_UNKNOWN = 4
    IS_NOT_UNKNOWN = 5


class SubLinkType(IntEnum):
    """how a subquery in an expression is used (SubLink.subLinkType)"""

    EXISTS_SUBLINK = 0  # EXISTS (SELECT ...)
    ALL_SUBLINK = 1  # x op ALL (SELECT ...)
    ANY_SUBLINK = 2  # x op ANY (SELECT ...), x IN (SELECT ...)
    ROWCOMPARE_SUBLINK = 3  # (x, y) op (SELECT a, b)
    EXPR_SUBLINK = 4  # (SELECT x): a scalar subquery
    MULTIEXPR_SUBLINK = 5  # UPDATE ... SET (a, b) = (SELECT ...)
    ARRAY_SUBLINK = 6  # ARRAY(SELECT ...)
    CTE_SUBLINK = 7  # a WITH query in a plan (the planner's)


class ParamKind(IntEnum):
    """where a parameter's value comes from (Param.paramkind)"""

    PARAM_EXTERN = 0  # the statement's own: $1
    PARAM_EXEC = 1  # the executor's
    PARAM_SUBLINK = 2  # a subquery's column, in x op ANY (SELECT ...)'s test
    PARAM_MULTIEXPR = 3  # a column of UPDATE ... SET (a, b) = (SELECT ...)


class GroupingSetKind(IntEnum):
    """a grouping set's kind (GroupingSet.kind): GROUP BY () is GROUPING_SET_EMPTY"""

    GROUPING_SET_EMPTY = 0
    GROUPING_SET_SIMPLE = 1
    GROUPING_SET_ROLLUP = 2
    GROUPING_SET_CUBE = 3
    GROUPING_SET_SETS = 4


class CompareType(IntEnum):
    """what a comparison operator does (cmptype.h, RowCompareExpr.cmptype): a btree
    family's strategies 1 to 5 are LT to GT (BTLessStrategyNumber...), NE the negator of
    a family's ="""

    COMPARE_INVALID = 0
    COMPARE_LT = 1
    COMPARE_LE = 2
    COMPARE_EQ = 3
    COMPARE_GE = 4
    COMPARE_GT = 5
    COMPARE_NE = 6
    COMPARE_OVERLAP = 7
    COMPARE_CONTAINED_BY = 8


class SQLValueFunctionOp(IntEnum):
    """which SQL value function (SQLValueFunction.op): CURRENT_DATE, CURRENT_USER..."""

    SVFOP_CURRENT_DATE = 0
    SVFOP_CURRENT_TIME = 1
    SVFOP_CURRENT_TIME_N = 2
    SVFOP_CURRENT_TIMESTAMP = 3
    SVFOP_CURRENT_TIMESTAMP_N = 4
    SVFOP_LOCALTIME = 5
    SVFOP_LOCALTIME_N = 6
    SVFOP_LOCALTIMESTAMP = 7
    SVFOP_LOCALTIMESTAMP_N = 8
    SVFOP_CURRENT_ROLE = 9
    SVFOP_CURRENT_USER = 10
    SVFOP_USER = 11
    SVFOP_SESSION_USER = 12
    SVFOP_CURRENT_CATALOG = 13
    SVFOP_CURRENT_SCHEMA = 14


class FrameOption(IntFlag):
    """a window's frame (WindowClause.frameOptions, parsenodes.h's FRAMEOPTION_*)"""

    NONDEFAULT = 0x00001
    RANGE = 0x00002
    ROWS = 0x00004
    GROUPS = 0x00008
    BETWEEN = 0x00010
    START_UNBOUNDED_PRECEDING = 0x00020
    END_UNBOUNDED_PRECEDING = 0x00040
    START_UNBOUNDED_FOLLOWING = 0x00080
    END_UNBOUNDED_FOLLOWING = 0x00100
    START_CURRENT_ROW = 0x00200
    END_CURRENT_ROW = 0x00400
    START_OFFSET_PRECEDING = 0x00800
    END_OFFSET_PRECEDING = 0x01000
    START_OFFSET_FOLLOWING = 0x02000
    END_OFFSET_FOLLOWING = 0x04000
    EXCLUDE_CURRENT_ROW = 0x08000
    EXCLUDE_GROUP = 0x10000
    EXCLUDE_TIES = 0x20000


class TableFuncType(IntEnum):
    """the table function of an RTE_TABLEFUNC (primnodes.h)"""

    TFT_XMLTABLE = 0
    TFT_JSON_TABLE = 1


class JsonConstructorType(IntEnum):
    """what a JSON constructor builds (JsonConstructorExpr.type)"""

    JSCTOR_JSON_OBJECT = 1
    JSCTOR_JSON_ARRAY = 2
    JSCTOR_JSON_OBJECTAGG = 3
    JSCTOR_JSON_ARRAYAGG = 4
    JSCTOR_JSON_PARSE = 5
    JSCTOR_JSON_SCALAR = 6
    JSCTOR_JSON_SERIALIZE = 7
