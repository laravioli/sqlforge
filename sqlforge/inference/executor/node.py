from typing import Protocol

from sqlforge.inference.structures.relation import Relation, Row

from .env import Env


class Node(Protocol):
    def __call__(self, env: Env) -> Row: ...


class Root(Protocol):
    def __call__(self, env: Env) -> Relation: ...
