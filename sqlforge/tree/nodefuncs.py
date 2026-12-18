from __future__ import annotations

from collections.abc import Iterator

from .enums import SubLinkType
from .nodes import *

BOOL_OID = 16
INT4_OID = 23
TEXT_OID = 25
XML_OID = 142
RECORD_OID = 2249
_IS_XMLSERIALIZE, _IS_DOCUMENT = 6, 7


def walk(node: Node) -> Iterator[Node]:
    stack: list = [node]
    while stack:
        n = stack.pop()
        if isinstance(n, tuple):
            stack.extend(n)
        elif isinstance(n, Node):
            yield n
            stack.extend(getattr(n, a) for a in n.__struct_fields__)


def expr_type(e: Node) -> Oid | None:
    """the OID of e's type, as PostgreSQL's exprType reads it from the node (REL_18_STABLE
    nodeFuncs.c): `u.name` its vartype, a call its funcresulttype, a predicate boolean;
    None for ARRAY(SELECT ...), whose array type the catalog would have to find, and for a
    node that is no expression"""
    match e:
        case Var(vartype=oid) | Const(consttype=oid) | Param(paramtype=oid):
            return oid
        case (
            Aggref(aggtype=oid)
            | WindowFunc(wintype=oid)
            | MergeSupportFunc(msftype=oid)
        ):
            return oid
        case GroupingFunc():
            return INT4_OID
        case SubscriptingRef(refrestype=oid) | FuncExpr(funcresulttype=oid):
            return oid
        case OpExpr(opresulttype=oid) | DistinctExpr(opresulttype=oid):
            return oid
        case NullIfExpr(opresulttype=oid):
            return oid
        case (
            ScalarArrayOpExpr()
            | BoolExpr()
            | RowCompareExpr()
            | NullTest()
            | BooleanTest()
            | JsonIsPredicate()
            | CurrentOfExpr()
        ):
            return BOOL_OID
        # a scalar subquery is its first column's type; ARRAY(...) the array of it
        case SubLink(
            subLinkType=SubLinkType.EXPR_SUBLINK,
            subselect=Query(targetList=(TargetEntry(expr=first), *_)),
        ):
            return expr_type(first)
        case SubLink(subLinkType=SubLinkType.ARRAY_SUBLINK):
            return None
        case SubLink(subLinkType=SubLinkType.MULTIEXPR_SUBLINK):
            return RECORD_OID
        case SubLink():
            return BOOL_OID
        case FieldSelect(resulttype=oid) | FieldStore(resulttype=oid):
            return oid
        case RelabelType(resulttype=oid) | CoerceViaIO(resulttype=oid):
            return oid
        case ArrayCoerceExpr(resulttype=oid) | ConvertRowtypeExpr(resulttype=oid):
            return oid
        case CoerceToDomain(resulttype=oid):
            return oid
        case CaseExpr(casetype=oid) | CaseTestExpr(typeId=oid):
            return oid
        case ArrayExpr(array_typeid=oid) | RowExpr(row_typeid=oid):
            return oid
        case CoalesceExpr(coalescetype=oid) | MinMaxExpr(minmaxtype=oid):
            return oid
        case SQLValueFunction(type=oid) | NextValueExpr(typeId=oid):
            return oid
        case XmlExpr(op=op):
            return {_IS_DOCUMENT: BOOL_OID, _IS_XMLSERIALIZE: TEXT_OID}.get(op, XML_OID)
        case JsonConstructorExpr(returning=JsonReturning(typid=oid)):
            return oid
        case JsonExpr(returning=JsonReturning(typid=oid)):
            return oid
        # the type of what they wrap
        case NamedArgExpr(arg=arg) | CollateExpr(arg=arg) | ReturningExpr(retexpr=arg):
            return expr_type(arg)
        case (
            JsonValueExpr(formatted_expr=Node() as arg)
            | InferenceElem(expr=Node() as arg)
        ):
            return expr_type(arg)
    return None


def tree_types(tree: Node) -> set[Oid]:
    """every type a tree names"""
    out: set[Oid] = set()
    stack: list[object] = [tree]
    while stack:
        match stack.pop():
            case tuple() as items:
                stack.extend(items)
            case Node() as node:
                match node:
                    case SetOperationStmt(colTypes=tuple() as oids):
                        out.update(oids)
                    case RangeTblEntry(coltypes=tuple() as oids):
                        out.update(oids)
                    case _:
                        if (oid := expr_type(node)) is not None:  # type: ignore
                            out.add(oid)
                stack.extend(getattr(node, f) for f in node.__struct_fields__)
    return out
