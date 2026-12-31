from typing import Protocol

from sqlforge.inference.eval.env import Env
from sqlforge.inference.structures.relation import Relation, Row


class Node(Protocol):
    def __call__(self, env: Env) -> Row: ...


class Root(Protocol):
    def __call__(self, env: Env) -> Relation: ...
