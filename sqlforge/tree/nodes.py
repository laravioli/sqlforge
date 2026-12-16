from __future__ import annotations

from msgspec import Struct


class Node(Struct, forbid_unknown_fields=True, tag=str.upper, tag_field="@"): ...
