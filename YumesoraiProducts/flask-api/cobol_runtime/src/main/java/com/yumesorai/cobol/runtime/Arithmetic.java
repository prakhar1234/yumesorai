package com.yumesorai.cobol.runtime;

import java.math.BigDecimal;
import java.math.BigInteger;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.List;

/**
 * Evaluates COBOL arithmetic statements with IBM Enterprise COBOL's rules for fixed-point
 * intermediate results ("Intermediate results and arithmetic precision" in the Programming Guide).
 *
 * <p>Each operation carries a number of integer places {@code i} and decimal places {@code d}:
 * {@code +} and {@code -} carry the larger {@code i} plus one and the larger {@code d}; {@code *}
 * carries the sums; a division carries the dividend's {@code i} plus the divisor's {@code d}, and
 * the larger of the dividend's minus the divisor's {@code d} and {@code dmax} decimal places, the
 * rest of the quotient being dropped. {@code dmax} is the most decimal places of any receiver (one
 * more for a {@code ROUNDED} receiver) and of any operand that is not a divisor or exponent. When
 * {@code i + d} exceeds 30 digits ({@code ARITH(COMPAT)}) or 31 ({@code ARITH(EXTEND)}), digits are
 * dropped as IBM's table says. A floating-point operand or a fractional exponent makes the whole
 * expression floating point.
 */
public final class Arithmetic {

  /** IBM's {@code ARITH} compiler option: the most digits of an intermediate result. */
  public enum Precision {
    /** {@code ARITH(COMPAT)}, the default: 30 digits. */
    COMPAT(30),
    /** {@code ARITH(EXTEND)}: 31 digits. */
    EXTEND(31);

    private final int digits;

    Precision(int digits) {
      this.digits = digits;
    }

    /** The most digits of an intermediate result. */
    public int digits() {
      return digits;
    }
  }

  /** {@code ARITH(COMPAT)}, IBM's default. */
  public static final Arithmetic COMPAT = new Arithmetic(Precision.COMPAT);

  /** {@code ARITH(EXTEND)}. */
  public static final Arithmetic EXTEND = new Arithmetic(Precision.EXTEND);

  private static final int MAX_STEPS = 100_000;
  private static final BigInteger EXPONENT_LIMIT = BigInteger.TEN.pow(9);

  private final int limit;

  private Arithmetic(Precision precision) {
    this.limit = precision.digits();
  }

  /**
   * {@code COMPUTE receivers = expr} (also {@code ADD}, {@code SUBTRACT}, {@code MULTIPLY} and
   * {@code DIVIDE} once written as an expression).
   *
   * @param expr the expression
   * @param receivers the receiving items, each with its own {@code ROUNDED} phrase
   * @return one outcome per receiver, in order
   */
  public List<Stored> compute(Expr expr, Receiver... receivers) {
    int dmax = receiverDecimals(receivers);
    dmax = Math.max(dmax, operandDecimals(expr, false));
    BigDecimal result = evaluate(expr, dmax);
    List<Stored> out = new ArrayList<>(receivers.length);
    for (Receiver r : receivers) {
      out.add(result == null ? Stored.noResult() : r.store(result));
    }
    return out;
  }

  /**
   * {@code DIVIDE dividend BY divisor GIVING quotient REMAINDER remainder}.
   *
   * <p>The remainder is the dividend minus the product of the divisor and the quotient as the
   * quotient item holds it before rounding: its decimal places, with its sign even when the item is
   * unsigned. After a size error on the quotient, the remainder is reported as a size error too.
   *
   * @return the outcomes for the quotient and the remainder
   */
  public List<Stored> divideWithRemainder(
      Expr dividend, Expr divisor, Receiver quotient, Receiver remainder) {
    int dmax = receiverDecimals(quotient, remainder);
    dmax = Math.max(dmax, operandDecimals(dividend, false));
    Ir a = new Evaluation(dmax).eval(dividend);
    Ir b = new Evaluation(dmax).eval(divisor);
    Ir q = a == null || b == null ? null : new Evaluation(dmax).divide(a, b);
    if (q == null) {
      return List.of(Stored.noResult(), Stored.noResult());
    }
    Stored qs = quotient.store(q.value());
    // the quotient cut to the item's decimal places, unrounded and with its sign (a quotient too
    // long for the item is a size error, reported on both receivers below)
    BigDecimal held = q.value().setScale(quotient.type().scale(), RoundingMode.DOWN);
    Stored rs = remainder.store(a.value().subtract(held.multiply(b.value())));
    if (qs.sizeError()) {
      rs = Stored.sizeError(rs.value());
    }
    return List.of(qs, rs);
  }

  private BigDecimal evaluate(Expr expr, int dmax) {
    if (isFloating(expr)) {
      double v = floating(expr);
      return Double.isFinite(v) ? new BigDecimal(v) : null;
    }
    Ir ir = new Evaluation(dmax).eval(expr);
    return ir == null ? null : ir.value();
  }

  private static int receiverDecimals(Receiver... receivers) {
    int d = 0;
    for (Receiver r : receivers) {
      d = Math.max(d, r.decimalsNeeded());
    }
    return d;
  }

  /** Most decimal places of the operands, divisors and exponents excepted. */
  private static int operandDecimals(Expr e, boolean excluded) {
    return switch (e) {
      case Expr.Operand o -> excluded ? 0 : o.decimals();
      case Expr.Negate n -> operandDecimals(n.operand(), excluded);
      case Expr.Binary b -> {
        boolean rightExcluded = b.op() == Expr.Op.DIVIDE || b.op() == Expr.Op.POWER;
        yield Math.max(
            operandDecimals(b.left(), false),
            operandDecimals(b.right(), rightExcluded && b.right() instanceof Expr.Operand));
      }
    };
  }

  /** Whether IBM evaluates the expression in floating point. */
  private static boolean isFloating(Expr e) {
    return switch (e) {
      case Expr.Operand o -> o.kind() == Expr.Kind.FLOATING;
      case Expr.Negate n -> isFloating(n.operand());
      case Expr.Binary b ->
          isFloating(b.left())
              || isFloating(b.right())
              || (b.op() == Expr.Op.POWER && hasDecimals(b.right()));
    };
  }

  private static boolean hasDecimals(Expr e) {
    return switch (e) {
      case Expr.Operand o -> o.decimals() > 0;
      case Expr.Negate n -> hasDecimals(n.operand());
      case Expr.Binary b ->
          b.op() == Expr.Op.DIVIDE || hasDecimals(b.left()) || hasDecimals(b.right());
    };
  }

  private static double floating(Expr e) {
    return switch (e) {
      case Expr.Operand o -> o.value().doubleValue();
      case Expr.Negate n -> -floating(n.operand());
      case Expr.Binary b -> {
        double x = floating(b.left());
        double y = floating(b.right());
        yield switch (b.op()) {
          case ADD -> x + y;
          case SUBTRACT -> x - y;
          case MULTIPLY -> x * y;
          case DIVIDE -> y == 0 ? Double.NaN : x / y;
          case POWER -> x == 0 && y <= 0 ? Double.NaN : Math.pow(x, y);
        };
      }
    };
  }

  /**
   * An intermediate result.
   *
   * @param value the value, with at most {@code d} decimals
   * @param i integer places carried
   * @param d decimal places carried
   */
  private record Ir(BigDecimal value, int i, int d) {}

  /** One evaluation with the statement's {@code dmax}. */
  private final class Evaluation {
    private final int dmax;

    Evaluation(int dmax) {
      this.dmax = dmax;
    }

    /** The result, or {@code null} after a division by zero. */
    Ir eval(Expr e) {
      return switch (e) {
        case Expr.Operand o ->
            new Ir(o.value().setScale(o.decimals(), RoundingMode.DOWN), o.integers(), o.decimals());
        case Expr.Negate n -> {
          Ir x = eval(n.operand());
          yield x == null ? null : new Ir(x.value().negate(), x.i(), x.d());
        }
        case Expr.Binary b -> binary(b);
      };
    }

    private Ir binary(Expr.Binary b) {
      Ir x = eval(b.left());
      Ir y = eval(b.right());
      if (x == null || y == null) {
        return null;
      }
      return switch (b.op()) {
        case ADD ->
            carried(x.value().add(y.value()), Math.max(x.i(), y.i()) + 1, Math.max(x.d(), y.d()));
        case SUBTRACT ->
            carried(
                x.value().subtract(y.value()), Math.max(x.i(), y.i()) + 1, Math.max(x.d(), y.d()));
        case MULTIPLY -> carried(x.value().multiply(y.value()), x.i() + y.i(), x.d() + y.d());
        case DIVIDE -> divide(x, y);
        case POWER -> power(x, b, y);
      };
    }

    Ir divide(Ir dividend, Ir divisor) {
      if (divisor.value().signum() == 0) {
        return null;
      }
      int d = Math.max(dividend.d() - divisor.d(), dmax);
      int i = dividend.i() + divisor.d();
      return carried(dividend.value().divide(divisor.value(), d, RoundingMode.DOWN), i, d);
    }

    private Ir power(Ir base, Expr.Binary b, Ir exponent) {
      BigInteger n = exponent.value().toBigInteger();
      if (n.signum() == 0) {
        return base.value().signum() == 0 ? null : new Ir(BigDecimal.ONE, 1, 0);
      }
      // IBM keeps the low-order nine digits of a longer exponent
      int p = n.abs().mod(EXPONENT_LIMIT).intValueExact();
      Ir result =
          b.right() instanceof Expr.Operand o && o.kind() == Expr.Kind.LITERAL
              ? literalPower(base, b.left(), p)
              : stepwise(base, p);
      if (n.signum() > 0) {
        return result;
      }
      return divide(new Ir(BigDecimal.ONE, 1, 0), result);
    }

    private Ir literalPower(Ir base, Expr baseExpr, int p) {
      BigDecimal exact = base.value().pow(p);
      int d = base.d() * p;
      int i =
          baseExpr instanceof Expr.Operand o && o.kind() == Expr.Kind.LITERAL
              ? integerDigits(exact)
              : base.i() * p;
      int total = i + d;
      boolean oddDigits = (base.i() + base.d()) % 2 != 0;
      if (total < limit || (total == limit && (oddDigits || p == 1))) {
        return new Ir(exact, i, d);
      }
      return stepwise(base, p);
    }

    /** The base multiplied by itself, each product held in {@code limit - dmax}, dmax places. */
    private Ir stepwise(Ir base, int p) {
      int ki = Math.max(limit - dmax, 0);
      if (base.d() == 0) {
        BigInteger m = BigInteger.TEN.pow(ki);
        BigInteger u = base.value().toBigInteger();
        BigInteger r = u.abs().modPow(BigInteger.valueOf(p), m);
        boolean negative = u.signum() < 0 && p % 2 != 0;
        return new Ir(new BigDecimal(negative ? r.negate() : r), ki, dmax);
      }
      if (p > MAX_STEPS) {
        throw new CobolArithmeticException("exponent " + p + " is too large for a decimal base");
      }
      BigDecimal r = cut(base.value(), ki, dmax);
      for (int k = 1; k < p; k++) {
        r = cut(r.multiply(base.value()), ki, dmax);
      }
      return new Ir(r, ki, dmax);
    }

    /** Applies IBM's table for results longer than the {@code ARITH} limit. */
    private Ir carried(BigDecimal value, int i, int d) {
      if (i + d <= limit) {
        return new Ir(value, i, d);
      }
      int ki;
      int kd;
      if (d <= dmax) {
        ki = limit - d;
        kd = d;
      } else if (i + dmax <= limit) {
        ki = i;
        kd = limit - i;
      } else {
        ki = limit - dmax;
        kd = dmax;
      }
      ki = Math.max(ki, 0);
      return new Ir(cut(value, ki, kd), ki, kd);
    }
  }

  private static int integerDigits(BigDecimal v) {
    BigInteger whole = v.abs().toBigInteger();
    return whole.signum() == 0 ? 1 : whole.toString().length();
  }

  /** Keeps {@code i} integer and {@code d} decimal places, dropping the rest. */
  private static BigDecimal cut(BigDecimal value, int i, int d) {
    BigDecimal scaled = value.setScale(d, RoundingMode.DOWN);
    BigInteger unscaled = scaled.unscaledValue();
    BigInteger kept = unscaled.abs().mod(BigInteger.TEN.pow(i + d));
    return new BigDecimal(unscaled.signum() < 0 ? kept.negate() : kept, d);
  }
}
