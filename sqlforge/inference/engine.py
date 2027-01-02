from __future__ import annotations

import logging
import time
from collections.abc import Sequence

from sqlforge.introspection.structures import (
    PGData,
    PGTypeRegister,
    PreparedSQL,
    ViewType,
)
from sqlforge.tree import TreeError, decode

from .catalog import Catalog
from .context import Context
from .exception import BudgetExceeded, Unsupported
from .infer import Analyzer
from .planner import Planner
from .structures.result import MAYBE_NULL, Analysis, AnalyzedSQL, ColumnResult

logger = logging.getLogger(__name__)


class Engine:
    def __init__(self, data: PGData):
        self.catalog = Catalog(data)

    def analyze(self, statements: Sequence[PreparedSQL]) -> Sequence[AnalyzedSQL]:

        s = time.perf_counter_ns()
        analyze = [AnalyzedSQL(stmt, self.analyze_one(stmt)) for stmt in statements]
        e = time.perf_counter_ns()
        size = len([a for a in analyze if a.analysis.error is None])
        logger.debug(size)
        if size:
            logger.debug("time : %f ms", (e - s) / (size * 1000000))

        return analyze

    def analyze_one(self, statement: PreparedSQL) -> Analysis:
        if statement.is_empty:
            return Analysis(columns=())

        error, internal = None, False
        size = len(statement.results)
        try:
            if statement.tree is None:
                # SET, SHOW, EXPLAIN, CALL
                raise Unsupported("a statement that is no query has no tree")
            stmt = decode(statement.tree)
            plan = Planner.stmt(stmt, self.catalog)
            columns = Analyzer(plan, Context(), self.catalog).run().result()

        except (TreeError, Unsupported, BudgetExceeded) as e:
            columns, error = (ColumnResult(MAYBE_NULL),) * size, str(e)

        except Exception as e:  # bug
            logger.warning(
                "inference failed on %s, all columns may be NULL",
                statement.name,
                exc_info=e,
            )
            columns, error, internal = (
                (ColumnResult(MAYBE_NULL),) * size,
                repr(e),
                True,
            )

        return Analysis(
            columns=columns,
            error=error,
            internal=internal,
        )

    def update_views(self, reg: PGTypeRegister):
        """Update reg views (in place) with engine result. Call engine.analyze first"""
        for oid, result in self.catalog.views.results.items():
            old_view = reg.get(oid)
            assert isinstance(old_view, ViewType)
            reg[oid] = old_view.update_nulls(r.nullability.may_null for r in result)
        return reg
