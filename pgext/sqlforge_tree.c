/*-------------------------------------------------------------------------
 *																		  *
 * sqlforge_tree.c														  *
 *	  The query tree PostgreSQL keeps for a prepared statement, as text,  *
 *	  with the casts its planner adds at set operations.				  *
 *																		  *
 *------------------------------------------------------------------------*/

#include "postgres.h"
#include "commands/prepare.h"
#include "fmgr.h"
#include "nodes/extensible.h"
#include "nodes/makefuncs.h"
#include "nodes/nodeFuncs.h"
#include "nodes/nodes.h"
#include "nodes/parsenodes.h"
#include "parser/parse_coerce.h"
#include "parser/parsetree.h"
#include "utils/builtins.h"

PG_MODULE_MAGIC;

PG_FUNCTION_INFO_V1(sqlforge_tree);

typedef struct SetOperationCasts
{
	ExtensibleNode node;
	SetOperationStmt *stmt;
	List *lcasts;
	List *rcasts;
} SetOperationCasts;

static void
casts_out(StringInfo str, const ExtensibleNode *node)
{
	const SetOperationCasts *casts = (const SetOperationCasts *)node;

	appendStringInfoString(str, " :stmt ");
	outNode(str, casts->stmt);
	appendStringInfoString(str, " :lcasts ");
	outNode(str, casts->lcasts);
	appendStringInfoString(str, " :rcasts ");
	outNode(str, casts->rcasts);
}

static void
casts_copy(ExtensibleNode *to, const ExtensibleNode *from)
{
	elog(ERROR, "copying a SetOperationCasts node is not supported");
}

static bool
casts_equal(const ExtensibleNode *a, const ExtensibleNode *b)
{
	elog(ERROR, "comparing SetOperationCasts nodes is not supported");
}

static void
casts_read(ExtensibleNode *node)
{
	elog(ERROR, "reading a SetOperationCasts node is not supported");
}

static const ExtensibleNodeMethods casts_methods = {
	.extnodename = "SetOperationCasts",
	.node_size = sizeof(SetOperationCasts),
	.nodeCopy = casts_copy,
	.nodeEqual = casts_equal,
	.nodeOut = casts_out,
	.nodeRead = casts_read,
};

void _PG_init(void)
{
	RegisterExtensibleNodeMethods(&casts_methods);
}

/* one arm's columns as the planner reads them: its Var or constant, cast and relabelled */
static List *
arm_casts(Query *query, Node *arm, SetOperationStmt *op)
{
	List *inputs = NIL;
	List *casts = NIL;
	ListCell *e;
	ListCell *t;
	ListCell *m;
	ListCell *c;

	if (IsA(arm, SetOperationStmt))
	{
		SetOperationStmt *nested = castNode(SetOperationStmt, arm);
		forthree(t, nested->colTypes, m, nested->colTypmods, c, nested->colCollations)
			inputs = lappend(inputs, makeVar(0, list_length(inputs) + 1, lfirst_oid(t), lfirst_int(m), lfirst_oid(c), 0));
	}
	else
	{
		int rtindex = castNode(RangeTblRef, arm)->rtindex;
		foreach_node(TargetEntry, column, rt_fetch(rtindex, query->rtable)->subquery->targetList)
		{
			Node *expr = (Node *)column->expr;
			if (column->resjunk)
				continue;
			if (IsA(expr, Const))
				inputs = lappend(inputs, expr);
			else
				inputs = lappend(inputs, makeVar(rtindex, column->resno, exprType(expr), exprTypmod(expr), exprCollation(expr), 0));
		}
	}
	forthree(e, inputs, t, op->colTypes, c, op->colCollations)
	{
		Node *expr = lfirst(e);

		if (exprType(expr) != lfirst_oid(t))
			expr = coerce_to_common_type(NULL, expr, lfirst_oid(t), "UNION/INTERSECT/EXCEPT");
		if (exprCollation(expr) != lfirst_oid(c))
			expr = applyRelabelType(expr, exprType(expr), exprTypmod(expr), lfirst_oid(c), COERCE_IMPLICIT_CAST, -1, false);
		casts = lappend(casts, expr);
	}
	return casts;
}

static Node *
with_casts(Query *query, SetOperationStmt *op)
{
	SetOperationCasts *casts = (SetOperationCasts *)newNode(sizeof(SetOperationCasts),
															T_ExtensibleNode);

	casts->node.extnodename = casts_methods.extnodename;
	casts->stmt = op;
	casts->lcasts = arm_casts(query, op->larg, op);
	casts->rcasts = arm_casts(query, op->rarg, op);
	if (IsA(op->larg, SetOperationStmt))
		op->larg = with_casts(query, castNode(SetOperationStmt, op->larg));
	if (IsA(op->rarg, SetOperationStmt))
		op->rarg = with_casts(query, castNode(SetOperationStmt, op->rarg));
	return (Node *)casts;
}

static bool
replace_setops(Node *node, void *context)
{
	if (node == NULL)
		return false;
	if (IsA(node, Query))
	{
		Query *query = (Query *)node;

		query_tree_walker(query, replace_setops, context, 0);
		if (query->setOperations != NULL)
			query->setOperations = with_casts(query, castNode(SetOperationStmt,
															  query->setOperations));
		return false;
	}
	return expression_tree_walker(node, replace_setops, context);
}

Datum sqlforge_tree(PG_FUNCTION_ARGS)
{
	char *name = text_to_cstring(PG_GETARG_TEXT_PP(0));
	PreparedStatement *statement = FetchPreparedStatement(name, true);
	ListCell *cell;

	foreach (cell, statement->plansource->query_list)
	{
		Query *query = lfirst_node(Query, cell);

		if (query->canSetTag && query->commandType != CMD_UTILITY)
		{
			Query *tree = copyObject(query);

			replace_setops((Node *)tree, NULL);
			PG_RETURN_TEXT_P(cstring_to_text(nodeToStringWithLocations(tree)));
		}
	}
	PG_RETURN_NULL();
}