"""An independent Python model of COBOL arithmetic, used by harness/arithmetic_check.py.

It reads the same case format as arithmetic_check/Check.java and computes the outcome twice:
with IBM Enterprise COBOL's rules for intermediate results (as the Java library should), and with
exact intermediate results (as GnuCOBOL does with -fno-arithmetic-osvs). A difference between
the library and GnuCOBOL is explained only when the library equals the IBM model and GnuCOBOL
equals the exact model, i.e. when IBM's documented precision alone changes the stored result.

Written separately from the Java code, from IBM's tables (Programming Guide, "Intermediate results
and arithmetic precision"): + and -: i = max(i1, i2) + 1, d = max(d1, d2); *: i = i1 + i2,
d = d1 + d2; /: i = dividend i + divisor d, d = max(dividend d - divisor d, dmax), the rest of the
quotient dropped; over 30 digits: the four-row table; ** with an integer literal: d = d1 * n,
i = i1 * n, else dmax decimals and 30 - dmax integers, multiplied step by step.
"""
from __future__ import annotations

import decimal
import math

D = decimal.Decimal
CTX = decimal.Context(prec=200, rounding=decimal.ROUND_DOWN)
LIMIT = 30
EXACT_DECIMALS = 40  # GnuCOBOL keeps many more quotient decimals than any receiver needs

MODES = {
    "TRUNCATION": decimal.ROUND_DOWN, "NEAREST_AWAY_FROM_ZERO": decimal.ROUND_HALF_UP,
    "AWAY_FROM_ZERO": decimal.ROUND_UP, "NEAREST_EVEN": decimal.ROUND_HALF_EVEN,
    "NEAREST_TOWARD_ZERO": decimal.ROUND_HALF_DOWN, "TOWARD_GREATER": decimal.ROUND_CEILING,
    "TOWARD_LESSER": decimal.ROUND_FLOOR, "PROHIBITED": None,
}


class NoResult(Exception):
    """Division by zero or zero to the power zero."""


def parse(text: str):
    tokens = text.split()
    pos = 0

    def node():
        nonlocal pos
        tok = tokens[pos]
        pos += 1
        if tok != "(":
            if tok.startswith("L:"):
                body = tok[2:].lstrip("+-")
                point = body.find(".")
                return ("lit", D(tok[2:]), point if point >= 0 else len(body), len(body) - point - 1 if point >= 0 else 0)
            spec, value = tok[2:].split(":")
            digits, scale, _ = spec.split(",")
            digits, scale = int(digits), int(scale)
            return ("item", D(value), max(digits - scale, 0), max(scale, 0))
        op = tokens[pos]
        pos += 1
        if op == "neg":
            out = ("neg", node())
        else:
            out = (op, node(), node())
        pos += 1  # ")"
        return out

    return node()


def _operand_decimals(n, excluded: bool = False) -> int:
    if n[0] in ("lit", "item"):
        return 0 if excluded else n[3]
    if n[0] == "neg":
        return _operand_decimals(n[1], excluded)
    right_excluded = n[0] in ("/", "**") and n[2][0] in ("lit", "item")
    return max(_operand_decimals(n[1]), _operand_decimals(n[2], right_excluded))


def _has_decimals(n) -> bool:
    if n[0] in ("lit", "item"):
        return n[3] > 0
    if n[0] == "neg":
        return _has_decimals(n[1])
    return n[0] == "/" or _has_decimals(n[1]) or _has_decimals(n[2])


def _floating(n) -> bool:
    if n[0] in ("lit", "item"):
        return False
    if n[0] == "neg":
        return _floating(n[1])
    return _floating(n[1]) or _floating(n[2]) or (n[0] == "**" and _has_decimals(n[2]))


def _float_value(n) -> float:
    if n[0] in ("lit", "item"):
        return float(n[1])
    if n[0] == "neg":
        return -_float_value(n[1])
    x, y = _float_value(n[1]), _float_value(n[2])
    if n[0] == "+":
        return x + y
    if n[0] == "-":
        return x - y
    if n[0] == "*":
        return x * y
    if n[0] == "/":
        if y == 0:
            raise NoResult
        return x / y
    if x == 0 and y <= 0:
        raise NoResult
    return math.pow(x, y)


def _keep(v: D, i: int, d: int) -> D:
    """Drop decimals beyond d and integer digits beyond i (truncation, sign kept)."""
    q = v.quantize(D(1).scaleb(-d), rounding=decimal.ROUND_DOWN, context=CTX)
    m = D(10) ** i
    whole = abs(q) % m if i > 0 else abs(q) - int(abs(q))
    return -whole if q < 0 else whole


class Model:
    def __init__(self, ibm: bool, dmax: int) -> None:
        self.ibm, self.dmax = ibm, dmax

    def limit(self, v: D, i: int, d: int) -> tuple[D, int, int]:
        if not self.ibm or i + d <= LIMIT:
            return v, i, d
        if d <= self.dmax:
            ki, kd = LIMIT - d, d
        elif i + self.dmax <= LIMIT:
            ki, kd = i, LIMIT - i
        else:
            ki, kd = LIMIT - self.dmax, self.dmax
        ki = max(ki, 0)
        return _keep(v, ki, kd), ki, kd

    def divide(self, a, b):
        if b[0] == 0:
            raise NoResult
        d = max(a[2] - b[2], self.dmax) if self.ibm else EXACT_DECIMALS
        q = (a[0] / b[0]).quantize(D(1).scaleb(-d), rounding=decimal.ROUND_DOWN, context=CTX) \
            if self.ibm else CTX.divide(a[0], b[0])
        return self.limit(q, a[1] + b[2], d)

    def eval(self, n):
        if n[0] in ("lit", "item"):
            return n[1], n[2], n[3]
        if n[0] == "neg":
            v, i, d = self.eval(n[1])
            return -v, i, d
        a, b = self.eval(n[1]), self.eval(n[2])
        if n[0] in ("+", "-"):
            v = CTX.add(a[0], b[0]) if n[0] == "+" else CTX.subtract(a[0], b[0])
            return self.limit(v, max(a[1], b[1]) + 1, max(a[2], b[2]))
        if n[0] == "*":
            return self.limit(CTX.multiply(a[0], b[0]), a[1] + b[1], a[2] + b[2])
        if n[0] == "/":
            return self.divide(a, b)
        return self.power(a, n, b)

    def power(self, base, n, exp):
        e = int(exp[0])
        if e == 0:
            if base[0] == 0:
                raise NoResult
            return D(1), 1, 0
        p = abs(e) % 10 ** 9
        if not self.ibm:
            r = CTX.power(base[0], p)
            res = (r, 0, 0)
        elif n[2][0] == "lit":
            exact = CTX.power(base[0], p)
            d = base[2] * p
            i = (len(str(int(abs(exact)))) if int(abs(exact)) else 1) if n[1][0] == "lit" else base[1] * p
            odd = (base[1] + base[2]) % 2 == 1
            if i + d < LIMIT or (i + d == LIMIT and (odd or p == 1)):
                res = (exact, i, d)
            else:
                res = self.steps(base, p)
        else:
            res = self.steps(base, p)
        if e > 0:
            return res
        return self.divide((D(1), 1, 0), res)

    def steps(self, base, p):
        ki = max(LIMIT - self.dmax, 0)
        r = _keep(base[0], ki, self.dmax)
        for _ in range(p - 1):
            r = _keep(CTX.multiply(r, base[0]), ki, self.dmax)
        return r, ki, self.dmax


class Receiver:
    def __init__(self, spec: str) -> None:
        p = spec.split(",")
        self.digits, self.scale, self.signed = int(p[0]), int(p[1]), p[2] == "true"
        self.storage, self.bytes, self.rounding = p[3], int(p[4]), p[5]

    def needed(self) -> int:
        return max(self.scale, 0) + (0 if self.rounding == "TRUNCATION" else 1)

    def store(self, v: D) -> tuple[D, bool]:
        """(value stored without a handler, size error)."""
        quantum = D(1).scaleb(-self.scale)
        mode = MODES[self.rounding]
        size_error = False
        if mode is None:
            exact = v.quantize(quantum, rounding=decimal.ROUND_DOWN, context=CTX)
            size_error = exact != v
            scaled = exact
        else:
            scaled = v.quantize(quantum, rounding=mode, context=CTX)
        if not self.signed:
            scaled = abs(scaled)
        unscaled = int(scaled.scaleb(self.scale, context=CTX))
        if self.storage != "BINARY_FULL":
            m = 10 ** self.digits
            fits = abs(unscaled) < m
            kept = abs(unscaled) % m * (-1 if unscaled < 0 else 1)
        else:
            bits = self.bytes * 8
            fits = -(1 << (bits - 1)) <= unscaled < (1 << (bits - 1)) if self.signed else 0 <= unscaled < (1 << bits)
            kept = unscaled % (1 << bits)
            if self.signed and kept >= 1 << (bits - 1):
                kept -= 1 << bits
        return D(kept).scaleb(-self.scale), size_error or not fits


def outcome(tsv: list[str], ibm: bool) -> list:
    """The values Check.java prints for a case, under IBM or exact intermediate results."""
    handler = tsv[2] == "Y"
    if tsv[0] == "R":
        q, r = Receiver(tsv[3]), Receiver(tsv[4])
        a, b = parse(tsv[5]), parse(tsv[6])
        dmax = max(q.needed(), r.needed(), _operand_decimals(a))
        m = Model(ibm, dmax)
        try:
            av, bv = m.eval(a), m.eval(b)
            qv = m.divide(av, bv)[0]
        except NoResult:
            return ["S"]
        qs, qerr = q.store(qv)
        held = qv.quantize(D(1).scaleb(-q.scale), rounding=decimal.ROUND_DOWN, context=CTX)
        rs, rerr = r.store(av[0] - held * bv[0])
        return ["S"] if qerr or rerr else [qs, rs]
    rec = Receiver(tsv[3])
    expr = parse(tsv[4])
    dmax = max(rec.needed(), _operand_decimals(expr))
    try:
        if _floating(expr):
            value = D(_float_value(expr))
        else:
            value = Model(ibm, dmax).eval(expr)[0]
    except (NoResult, OverflowError, ValueError):
        return ["S"] if handler else ["THROW"]
    stored, err = rec.store(value)
    if handler and err:
        return ["S"]
    return [stored]
