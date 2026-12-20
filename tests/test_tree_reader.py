"""Specific: the reader of PostgreSQL's text, the Cython parse (sqlforge/tree/_reader.pyx)
then msgspec's conversion, no server."""

from __future__ import annotations

import random
import string
from enum import IntEnum
from typing import Literal

import pytest
from msgspec import ValidationError, convert
from support.tree_writer import out_token, write

from sqlforge.tree._reader import TreeError, parse
from sqlforge.tree.nodes import Node


class Color(IntEnum):
    """an enum of the reader's tests"""

    RED = 0
    GREEN = 1


type BoolOp = Literal["and", "or", "not"]
BOOLOPS: list[BoolOp] = ["and", "or", "not"]


class Leaf(Node, frozen=True):
    """a node with a field of each kind of value a token is"""

    number: int
    ratio: float
    flag: bool
    name: str | None
    letter: str | None
    color: Color
    boolop: BoolOp


class Branch(Node, frozen=True):
    """a node holding nodes, lists, a bitmapset, a constant's value"""

    leaf: Leaf | None
    items: tuple[Leaf | Branch, ...] | None
    names: tuple[str, ...] | None
    ints: tuple[int, ...] | None
    members: frozenset[int]
    value: bytes | None


def read(text: str) -> Leaf | Branch:
    """the tree a text holds, made into this file's classes as sqlforge.tree.read makes
    PostgreSQL's"""
    try:
        return convert(parse(text), Leaf | Branch, strict=False)
    except ValidationError as e:
        raise TreeError(str(e)) from None


# names that look like another token, or need PostgreSQL's backslashes
NAMES = [
    "true", "false", ".5", "-.5", "+1", "1x", "-1", "<>", '""', '"', "\\", "a b(c)",
    "{x}", "x\ny\tz", "é", "１２", "nan", "inf", ":varno", "[", "]", "", "b101", "id",
    "null", "1",
]  # fmt: skip


def leaf(rng: random.Random) -> Leaf:
    return Leaf(
        number=rng.choice([0, -1, 7, 2**31, 2**64, -(2**63)]),
        ratio=rng.choice([0.5, -1.25, 1e300, 1e-05, 3.0]),
        flag=rng.random() < 0.5,
        name=rng.choice([None, *NAMES, *random_names(rng)]),
        letter=rng.choice([None, "r", "v", "(", " ", "1"]),
        color=rng.choice(list(Color)),
        boolop=rng.choice(BOOLOPS),
    )


def random_names(rng: random.Random) -> list[str]:
    alphabet = string.printable + "éß∑"
    return ["".join(rng.choices(alphabet, k=rng.randint(1, 12))) for _ in range(3)]


def branch(rng: random.Random, depth: int = 0) -> Branch:
    return Branch(
        leaf=rng.choice([None, leaf(rng)]),
        items=rng.choice(
            [
                None,
                tuple(
                    branch(rng, depth + 1)
                    if depth < 3 and rng.random() < 0.3
                    else leaf(rng)
                    for _ in range(rng.randint(1, 4))
                ),
            ]
        ),
        names=rng.choice(
            [None, tuple(rng.choice([*NAMES, *random_names(rng)]) for _ in range(3))]
        ),
        ints=rng.choice([None, tuple(rng.randint(-5, 2**32) for _ in range(3))]),
        members=frozenset(rng.sample(range(50), rng.randint(0, 4))),
        value=rng.choice(
            [None, b"", bytes([1, 0, 0, 0, 0, 0, 0, 0]), bytes(range(256))]
        ),
    )


@pytest.mark.parametrize("seed", range(300))
def test_round_trip(seed: int) -> None:
    """a tree written as PostgreSQL writes it reads back as itself"""
    rng = random.Random(seed)
    tree = branch(rng)
    assert read(write(tree, rng)) == tree


@pytest.mark.parametrize("name", NAMES)
def test_string_field_is_its_text(name: str) -> None:
    """a string field is its text, whatever it looks like (a column named true: :name
    true)"""
    text = f"{{LEAF :number 1 :ratio 1.5 :flag true :name {out_token(name)} :letter r"
    text += " :color 1 :boolop or}"
    found = read(text)
    assert isinstance(found, Leaf)
    assert found.name == name and found.color is Color.GREEN and found.boolop == "or"


def test_parse() -> None:
    """the parse cuts the text into values by their shape alone: every other token is its
    text, which only its field's type makes into something else"""
    found = parse(
        '{BRANCH :leaf <> :names ("id" "" "1.5") :ints (o 4294967295 0) :members (b)'
        " :flag true :ratio .5 :value 4 [ 1 0 -48 127 0 0 0 0 ]}"
    )
    assert found == {
        "@": "BRANCH",
        "leaf": None,
        "names": ["id", "", "1.5"],
        "ints": ["4294967295", "0"],
        "members": [],
        "flag": "true",
        "ratio": ".5",
        "value": bytes([1, 0, 208, 127, 0, 0, 0, 0]),
    }


def test_extensible_node() -> None:
    """SetOperationCasts reads as its stmt; any other ExtensibleNode is a TreeError"""
    found = parse(
        "{EXTENSIBLENODE :extnodename SetOperationCasts :stmt {SETOPERATIONSTMT :op 1}"
        " :lcasts <> :rcasts <>}"
    )
    assert found == {"@": "SETOPERATIONSTMT", "op": "1", "lcasts": None, "rcasts": None}
    with pytest.raises(TreeError):
        parse("{EXTENSIBLENODE :extnodename Other :stmt {SETOPERATIONSTMT :op 1}}")


def test_equal_ignored_left_out() -> None:
    """the fields PostgreSQL's equal() ignores are left out, a list's value read to its end:
    the fields after it are whole"""
    found = parse(
        "{GROUPINGFUNC :args <> :refs (i 1 2) :cols <> :agglevelsup 0 :location 7}"
    )
    assert found == {"@": "GROUPINGFUNC", "args": None, "agglevelsup": "0"}


def test_shapes() -> None:
    """each value made into its field's type"""
    found = read(
        "{BRANCH :leaf <> :items ({LEAF :number 0 :ratio 0 :flag false :name <> :letter <>"
        ' :color 0 :boolop not}) :names ("id" "" "1.5" "true") :ints (o 4294967295 0)'
        " :members (b 3 1) :value 4 [ 1 0 -48 127 0 0 0 0 ]}"
    )
    assert isinstance(found, Branch) and found.items is not None
    assert found.items[0] == Leaf(0, 0.0, False, None, None, Color.RED, "not")
    assert found.names == ("id", "", "1.5", "true")
    assert found.ints == (4294967295, 0) and found.members == frozenset({1, 3})
    assert found.value == bytes([1, 0, 208, 127, 0, 0, 0, 0])


@pytest.mark.parametrize(
    "text",
    [
        "{NOPE :x 1}",
        "{BRANCH :leaf <> :nope 1}",
        "{LEAF :number 1 :ratio 1 :flag true :name x :letter r :color 7 :boolop and}",
        "{LEAF :number x :ratio 1 :flag true :name x :letter r :color 0 :boolop and}",
        "{LEAF :number 1 :ratio 1 :flag yes :name x :letter r :color 0 :boolop and}",
        "{LEAF :number 1 :ratio 1 :flag true :name x :letter r :color 0 :boolop xor}",
        "{LEAF :number 1 :ratio 1 :flag true :name x :letter r :color 0}",
        "(" * 4000 + ")" * 4000,
    ],
)
def test_not_a_tree(text: str) -> None:
    """a tree the classes don't describe (a node, a field or a value of another PostgreSQL
    version), or deeper than the reader goes, is a TreeError"""
    with pytest.raises(TreeError):
        read(text)


def test_deep_tree() -> None:
    """a tree as deep as PostgreSQL's long chains (1 + 1 + ...) reads"""
    deep = Branch(None, None, None, None, frozenset(), None)
    text = "{BRANCH :leaf <> :items <> :names <> :ints <> :members (b) :value <>}"
    for _ in range(700):
        deep = Branch(None, (deep,), None, None, frozenset(), None)
        text = f"{{BRANCH :leaf <> :items ({text}) :names <> :ints <> :members (b) :value <>}}"
    assert read(text) == deep
