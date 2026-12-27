class Unsupported(Exception):
    """Engine Error"""


class BudgetExceeded(Unsupported):
    """the statement is too large to analyse"""
