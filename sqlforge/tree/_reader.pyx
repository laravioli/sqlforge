# cython: language_level=3
import re

from cpython.unicode cimport PyUnicode_DecodeUTF8
from libc.string cimport memchr, memcmp


cdef int MAX_DEPTH = 3000

ESCAPED = re.compile(rb"\\(.)", re.DOTALL)
EQUAL_IGNORED = frozenset(
    {
        # ParseLoc
        "location",
        "list_start",  # ArrayExpr
        "list_end",  # ArrayExpr
        "stmt_location",  # Query
        "stmt_len",  # Query
        # CoercionForm
        "funcformat",  # FuncExpr
        "relabelformat",  # RelabelType
        "coerceformat",  # CoerceViaIO, ArrayCoerceExpr
        "convertformat",  # ConvertRowtypeExpr
        "row_format",  # RowExpr
        "coercionformat",  # CoerceToDomain
        # equal_ignore
        "varnosyn",  # Var
        "varattnosyn",  # Var
        "aggtranstype",  # Aggref
        "aggpresorted",  # Aggref
        "refs",  # GroupingFunc
        "cols",  # GroupingFunc
    }
)


class TreeError(Exception):...


cdef inline bint is_space(char c) noexcept:
    return c in b" \n\t"


cdef inline bint is_bracket(char c) noexcept:
    return c in b"(){}"


def parse(str text) -> dict:
    cdef Reader reader = Reader(text)
    reader.next()
    tree = reader.value()
    return tree



cdef class Reader:

    cdef bytes data
    cdef const char* s
    
    cdef Py_ssize_t n
    cdef Py_ssize_t pos  # where the next token is looked for
    cdef Py_ssize_t start
    cdef Py_ssize_t length
    cdef int depth

    def __init__(self, str text):
        self.data = text.encode("UTF-8")
        self.s = self.data
        self.n = len(self.data)
        self.pos = 0
        self.depth = 0


    cdef int next(self) except -1:
        """
        the next token: whitespace separates tokens, a bracket is a token of its own.

        Raise: TreeError at the end of the text
        """
        cdef Py_ssize_t i = self.pos

        while i < self.n and is_space(self.s[i]):
            i += 1
        self.start = i

        if i == self.n:
            self.fail("the text ends too early")

        if is_bracket(self.s[i]):
            i += 1
        else:
            while i < self.n and not is_space(self.s[i]) and not is_bracket(self.s[i]):
                # backslash keeps the byte after it in its token
                i += 2 if self.s[i] == c'\\' and i + 1 < self.n else 1
        self.length = i - self.start
        self.pos = i
        return 0


    cdef int fail(self, str what) except -1:
        raise TreeError(f"{what}, at byte {self.start} of the text")

    cdef bint token_is(self, const char* text, Py_ssize_t size) noexcept:
        return self.length == size and memcmp(self.s + self.start, text, size) == 0

    cdef int enter(self) except -1:
        self.depth += 1
        if self.depth > MAX_DEPTH:
            self.fail(f"a tree deeper than {MAX_DEPTH}")
        return 0

    cdef object value(self):
        cdef char c = self.s[self.start]

        if c == c'{':
            return self.node()
        if c == c'(':
            return self.list()
        if self.token_is("<>", 2):
            return None
        if c == c'"' and self.length > 1 and self.s[self.start + self.length - 1] == c'"':
            return self.text(self.start + 1, self.length - 2)  # a String node
        if self.datum_follows():
            return self.datum()
            
        return self.text(self.start, self.length)

    cdef dict node(self):
        """{LABEL :field value ...}"""
        self.enter()
        self.next() # a node's label

        cdef dict node = {"@": self.text(self.start, self.length)}

        while True:
            #field
            self.next()
            if self.token_is("}", 1):
                break
            name = self.text(self.start + 1, self.length - 1)
            #value
            self.next()
            value = self.value()
            if name not in EQUAL_IGNORED:
                node[name] = value

        self.depth -= 1
        if node["@"] == "EXTENSIBLENODE":
            if node["extnodename"] != "SetOperationCasts":
                self.fail(f"unknown ExtensibleNode {node['extnodename']}")
            stmt = node.pop("stmt")
            del node["@"], node["extnodename"]
            stmt.update(node)
            return stmt
        return node

    cdef list list(self):
        """(...) or (b ...) """
        self.enter()
        self.next()

        if self.length == 1 and self.s[self.start] in b"ioxb":
            self.next()

        cdef list values = []

        while not self.token_is(")", 1):
            values.append(self.value())
            self.next()

        self.depth -= 1
        return values

    cdef bint datum_follows(self) noexcept:
        cdef Py_ssize_t i = self.pos
        if not c'0' <= self.s[self.start] <= c'9':
            return False
        while i < self.n and is_space(self.s[i]):
            i += 1
        return i < self.n and self.s[i] == c'['

    cdef bytes datum(self):
        """a constant's bytes: after its length (the current token), [ then each byte
        written as a char (-128 to 127, or 0 to 255 where char is unsigned), then ]"""
        cdef bytearray out = bytearray()
        self.next()  # [
        self.next()
        while not self.token_is("]", 1):
            out.append(int(self.s[self.start:self.start + self.length]) & 0xFF)
            self.next()
        return bytes(out)

    cdef str text(self, Py_ssize_t start, Py_ssize_t length):
        """a token's text, without the backslashes that protect its bytes"""
        if memchr(self.s + start, c'\\', length) == NULL:
            return PyUnicode_DecodeUTF8(self.s + start, length, "strict")

        cdef bytes raw = ESCAPED.sub(rb"\1", self.s[start:start + length])
        return raw.decode("UTF-8", "strict")


