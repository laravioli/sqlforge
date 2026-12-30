from collections.abc import Sequence

from msgspec import Struct

from .scan import Scan


class From(Struct, frozen=True):
    items: Sequence[Scan]
