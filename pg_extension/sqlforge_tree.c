#include "postgres.h"

#include "commands/prepare.h"
#include "fmgr.h"
#include "nodes/nodes.h"
#include "nodes/parsenodes.h"
#include "utils/builtins.h"

PG_MODULE_MAGIC;

PG_FUNCTION_INFO_V1(sqlforge_tree);

Datum sqlforge_tree(PG_FUNCTION_ARGS)
{
	char *name = text_to_cstring(PG_GETARG_TEXT_PP(0));
	PreparedStatement *statement = FetchPreparedStatement(name, true);
	ListCell *cell;

	foreach (cell, statement->plansource->query_list)
	{
		Query *query = lfirst_node(Query, cell);

		if (query->canSetTag && query->commandType != CMD_UTILITY)
			PG_RETURN_TEXT_P(cstring_to_text(nodeToStringWithLocations(query)));
	}
	PG_RETURN_NULL();
}
