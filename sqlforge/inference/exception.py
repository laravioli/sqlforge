class Unsupported(Exception):
    """Engine Error"""


class BudgetExceeded(Exception):
    """the statement is too large to analyse"""


class ByPassed(Unsupported):
    pass


class UnknownColumn(Unsupported):
    pass


class StarNotExpanded(Unsupported):
    pass
