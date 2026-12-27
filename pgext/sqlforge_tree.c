/*-------------------------------------------------------------------------
 *																		  *
 * sqlforge_tree.c														  *
 *	  The query tree PostgreSQL keeps for a prepared statement and add:   *
 *		- the casts its planner adds at set operations, and the column	  *
 *	    - types its parser gives a function in FROM.					  *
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
#include "parser/parse_relation.h"
#include "parser/parsetree.h"
#include "utils/builtins.h"

PG_MODULE_MAGIC;

PG_FUNCTION_INFO_V1(sqlforge_tree);

typedef struct SetOperationCasts
{
	ExtensibleNode node;
	SetOperationStmt *stmt;
	List	   *lcasts;
	List	   *rcasts;
} SetOperationCasts;

static void
casts_out(StringInfo str, const ExtensibleNode *node)
{
	const SetOperationCasts *casts = (const SetOperationCasts *) node;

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

void
_PG_init(void)
{
	RegisterExtensibleNodeMethods(&casts_methods);
}

static List *
build_arm_casts(Query *query, Node *arm, SetOperationStmt *op)
{
	List	   *inputs = NIL;
	List	   *casts = NIL;
	ListCell   *lc;
	ListCell   *lct;
	ListCell   *lcm;
	ListCell   *lcc;

	if (IsA(arm, SetOperationStmt))
	{
		SetOperationStmt *nested = castNode(SetOperationStmt, arm);

		forthree(lct, nested->colTypes, lcm, nested->colTypmods,
				 lcc, nested->colCollations)
			inputs = lappend(inputs, makeVar(0, list_length(inputs) + 1,
											 lfirst_oid(lct), lfirst_int(lcm),
											 lfirst_oid(lcc), 0));
	}
	else
	{
		int			rtindex = castNode(RangeTblRef, arm)->rtindex;
		Query	   *subquery = rt_fetch(rtindex, query->rtable)->subquery;

		foreach_node(TargetEntry, tle, subquery->targetList)
		{
			Node	   *expr = (Node *) tle->expr;

			if (tle->resjunk)
				continue;
			if (!IsA(expr, Const))
				expr = (Node *) makeVar(rtindex, tle->resno, exprType(expr),
										exprTypmod(expr),
										exprCollation(expr), 0);
			inputs = lappend(inputs, expr);
		}
	}
	forthree(lc, inputs, lct, op->colTypes, lcc, op->colCollations)
	{
		Node	   *expr = lfirst(lc);

		if (exprType(expr) != lfirst_oid(lct))
			expr = coerce_to_common_type(NULL, expr, lfirst_oid(lct),
										 "UNION/INTERSECT/EXCEPT");
		if (exprCollation(expr) != lfirst_oid(lcc))
			expr = applyRelabelType(expr, exprType(expr), exprTypmod(expr),
									lfirst_oid(lcc), COERCE_IMPLICIT_CAST,
									-1, false);
		casts = lappend(casts, expr);
	}
	return casts;
}

static Node *
make_setop_casts(Query *query, SetOperationStmt *op)
{
	SetOperationCasts *casts;

	casts = (SetOperationCasts *) newNode(sizeof(SetOperationCasts),
										  T_ExtensibleNode);

	casts->node.extnodename = casts_methods.extnodename;
	casts->stmt = op;
	casts->lcasts = build_arm_casts(query, op->larg, op);
	casts->rcasts = build_arm_casts(query, op->rarg, op);
	if (IsA(op->larg, SetOperationStmt))
		op->larg = make_setop_casts(query,
									castNode(SetOperationStmt, op->larg));
	if (IsA(op->rarg, SetOperationStmt))
		op->rarg = make_setop_casts(query,
									castNode(SetOperationStmt, op->rarg));
	return (Node *) casts;
}

static void
set_function_coltypes(RangeTblEntry *rte, int rtindex)
{
	List	   *vars = NIL;
	ListCell   *lc;

	expandRTE(rte, rtindex, 0, VAR_RETURNING_DEFAULT, -1, true, NULL, &vars);
	lc = list_head(vars);
	foreach_node(RangeTblFunction, rtfunc, rte->functions)
	{
		List	   *coltypes = NIL;

		for (int i = 0; i < rtfunc->funccolcount; i++)
		{
			coltypes = lappend_oid(coltypes, exprType(lfirst(lc)));
			lc = lnext(vars, lc);
		}
		rtfunc->funccoltypes = coltypes;
	}
}

static bool
annotate_query_walker(Node *node, void *context)
{
	if (node == NULL)
		return false;
	if (IsA(node, Query))
	{
		Query	   *query = (Query *) node;
		int			rtindex = 0;

		query_tree_walker(query, annotate_query_walker, context, 0);
		if (query->setOperations != NULL)
			query->setOperations =
				make_setop_casts(query, castNode(SetOperationStmt,
												 query->setOperations));
		foreach_node(RangeTblEntry, rte, query->rtable)
		{
			rtindex++;
			if (rte->rtekind == RTE_FUNCTION)
				set_function_coltypes(rte, rtindex);
		}
		return false;
	}
	return expression_tree_walker(node, annotate_query_walker, context);
}

Datum
sqlforge_tree(PG_FUNCTION_ARGS)
{
	char	   *name = text_to_cstring(PG_GETARG_TEXT_PP(0));
	PreparedStatement *entry = FetchPreparedStatement(name, true);
	ListCell   *lc;

	foreach(lc, entry->plansource->query_list)
	{
		Query	   *query = lfirst_node(Query, lc);

		if (query->canSetTag && query->commandType != CMD_UTILITY)
		{
			Query	   *tree = copyObject(query);

			annotate_query_walker((Node *) tree, NULL);
			PG_RETURN_TEXT_P(cstring_to_text(nodeToStringWithLocations(tree)));
		}
	}
	PG_RETURN_NULL();
}
