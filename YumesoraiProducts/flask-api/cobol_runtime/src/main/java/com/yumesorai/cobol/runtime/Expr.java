package com.yumesorai.cobol.runtime;

import java.math.BigDecimal;
import java.util.Objects;

/**
 * A COBOL arithmetic expression ({@code A + B * C}), built by translated code and evaluated by
 * {@link Arithmetic} with IBM's rules for intermediate results.
 */
public sealed interface Expr permits Expr.Operand, Expr.Binary, Expr.Negate {

  /** The five arithmetic operators. */
  enum Op {
    ADD,
    SUBTRACT,
    MULTIPLY,
    DIVIDE,
    POWER
  }

  /** What an operand is: its kind decides how IBM sizes intermediate results. */
  enum Kind {
    /** A data item: its size comes from its PICTURE. */
    ITEM,
    /** A numeric literal: its size comes from the digits as written. */
    LITERAL,
    /** A floating-point item or literal ({@code COMP-1}, {@code COMP-2}, {@code 1.5E3}). */
    FLOATING
  }

  /**
   * A value with the integer and decimal places it is defined with.
   *
   * @param value the value
   * @param integers integer places ({@code S9(5)V99}: 5)
   * @param decimals decimal places ({@code S9(5)V99}: 2)
   * @param kind data item, literal or floating point
   */
  record Operand(BigDecimal value, int integers, int decimals, Kind kind) implements Expr {
    /** Checks the parts. */
    public Operand {
      Objects.requireNonNull(value, "value");
      Objects.requireNonNull(kind, "kind");
      if (integers < 0 || decimals < 0) {
        throw new IllegalArgumentException("places must not be negative");
      }
    }
  }

  /**
   * An operation on two expressions.
   *
   * @param op the operator
   * @param left the left operand (the dividend of a division, the base of a power)
   * @param right the right operand (the divisor, the exponent)
   */
  record Binary(Op op, Expr left, Expr right) implements Expr {
    /** Checks the parts. */
    public Binary {
      Objects.requireNonNull(op, "op");
      Objects.requireNonNull(left, "left");
      Objects.requireNonNull(right, "right");
    }
  }

  /**
   * A unary minus.
   *
   * @param operand the negated expression
   */
  record Negate(Expr operand) implements Expr {
    /** Checks the part. */
    public Negate {
      Objects.requireNonNull(operand, "operand");
    }
  }

  /** A data item holding {@code value}, defined with {@code type}. */
  static Expr item(BigDecimal value, NumericType type) {
    int decimals = Math.max(type.scale(), 0);
    int integers = Math.max(type.digits() - type.scale(), 0);
    return new Operand(value, integers, decimals, Kind.ITEM);
  }

  /** A numeric literal as written in the program ({@code 0.20}, {@code -3}, {@code +100}). */
  static Expr literal(String text) {
    String digits = text.strip();
    if (digits.startsWith("+") || digits.startsWith("-")) {
      digits = digits.substring(1);
    }
    int point = digits.indexOf('.');
    int integers = point < 0 ? digits.length() : point;
    int decimals = point < 0 ? 0 : digits.length() - point - 1;
    return new Operand(new BigDecimal(text.strip()), integers, decimals, Kind.LITERAL);
  }

  /** A floating-point item or literal; the whole expression is then evaluated in floating point. */
  static Expr floating(double value) {
    return new Operand(new BigDecimal(value), 0, 0, Kind.FLOATING);
  }

  /** {@code left + right}. */
  static Expr add(Expr left, Expr right) {
    return new Binary(Op.ADD, left, right);
  }

  /** {@code left - right}. */
  static Expr subtract(Expr left, Expr right) {
    return new Binary(Op.SUBTRACT, left, right);
  }

  /** {@code left * right}. */
  static Expr multiply(Expr left, Expr right) {
    return new Binary(Op.MULTIPLY, left, right);
  }

  /** {@code dividend / divisor}. */
  static Expr divide(Expr dividend, Expr divisor) {
    return new Binary(Op.DIVIDE, dividend, divisor);
  }

  /** {@code base ** exponent}. */
  static Expr power(Expr base, Expr exponent) {
    return new Binary(Op.POWER, base, exponent);
  }

  /** {@code -operand}. */
  static Expr negate(Expr operand) {
    return new Negate(operand);
  }
}
