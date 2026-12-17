package com.yumesorai.cobol.runtime;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.yumesorai.cobol.runtime.BinaryInteger.Trunc;
import java.math.BigDecimal;
import java.util.List;
import org.junit.jupiter.api.Test;

class ArithmeticTest {

  private static Expr item(String value, String picture) {
    return Expr.item(new BigDecimal(value), NumericType.of(picture));
  }

  private static Receiver into(String picture) {
    return Receiver.decimal(NumericType.of(picture));
  }

  private static Stored compute(Expr e, Receiver r) {
    return Arithmetic.COMPAT.compute(e, r).get(0);
  }

  private static void assertStored(String expected, boolean sizeError, Stored s) {
    assertEquals(0, new BigDecimal(expected).compareTo(s.value()), () -> "value " + s.value());
    assertEquals(sizeError, s.sizeError());
  }

  @Test
  void division_keepsDmaxDecimals_soLaterOperationsSeeTheTruncatedQuotient() {
    Expr abc = Expr.multiply(Expr.divide(item("10", "99"), item("4", "99")), item("4", "99"));
    assertStored("8", false, compute(abc, into("99")));
    // ROUNDED carries one more decimal place: 2.5 * 4
    assertStored("10", false, compute(abc, into("99").rounded(Rounding.NEAREST_AWAY_FROM_ZERO)));
    assertStored(
        "3",
        false,
        compute(
            Expr.divide(Expr.literal("10"), Expr.literal("4")),
            into("9").rounded(Rounding.NEAREST_AWAY_FROM_ZERO)));
    Expr thirds =
        Expr.multiply(Expr.divide(item("12.34", "S9(4)V99"), Expr.literal("3")), Expr.literal("3"));
    assertStored("12.33", false, compute(thirds, into("S9(3)V99")));
    assertStored(
        "4.93",
        false,
        compute(Expr.divide(item("12.34", "S9(4)V99"), item("2.5", "S9(4)V99")), into("S9(3)V99")));
  }

  @Test
  void sizeError_receiverDigitsOrBinaryCapacity() {
    assertStored("50", true, compute(Expr.literal("150"), into("99")));
    Receiver bin = Receiver.binary(NumericType.of("S9(4)"), Trunc.BIN);
    assertStored("-32536", true, compute(Expr.literal("33000"), bin));
    assertStored("12000", false, compute(Expr.literal("12000"), bin));
    assertStored(
        "4464",
        true,
        compute(Expr.literal("70000"), Receiver.binary(NumericType.of("9(4)"), Trunc.BIN)));
    Receiver std = Receiver.binary(NumericType.of("S9(4)"), Trunc.STD);
    assertStored("2000", true, compute(Expr.literal("12000"), std));
    assertStored("5", false, compute(Expr.literal("-5"), into("9")));
  }

  @Test
  void rounding_modes() {
    Expr minus = item("-2.5", "S9V9");
    Expr plus = item("2.5", "S9V9");
    assertStored("-3", false, compute(minus, into("S9").rounded(Rounding.NEAREST_AWAY_FROM_ZERO)));
    assertStored("2", false, compute(plus, into("S9").rounded(Rounding.NEAREST_EVEN)));
    assertStored(
        "4", false, compute(item("3.5", "S9V9"), into("S9").rounded(Rounding.NEAREST_EVEN)));
    assertStored("-3", false, compute(minus, into("S9").rounded(Rounding.TOWARD_LESSER)));
    assertStored("3", false, compute(plus, into("S9").rounded(Rounding.TOWARD_GREATER)));
    assertStored("-2", false, compute(minus, into("S9").rounded(Rounding.NEAREST_TOWARD_ZERO)));
    assertStored(
        "3", false, compute(item("2.1", "S9V9"), into("S9").rounded(Rounding.AWAY_FROM_ZERO)));
    assertStored("-2", false, compute(minus, into("S9")));
    assertStored("2", true, compute(plus, into("S9").rounded(Rounding.PROHIBITED)));
    assertStored("2", false, compute(item("2.0", "S9V9"), into("S9").rounded(Rounding.PROHIBITED)));
  }

  @Test
  void divisionByZero_hasNoResult() {
    Stored s = compute(Expr.divide(Expr.literal("10"), item("0", "9")), into("99"));
    assertTrue(s.sizeError());
    assertNull(s.value());
    assertThrows(CobolArithmeticException.class, s::valueWithoutHandler);
    assertTrue(compute(Expr.power(item("0", "9"), Expr.literal("0")), into("9")).sizeError());
  }

  @Test
  void divideWithRemainder() {
    List<Stored> qr =
        Arithmetic.COMPAT.divideWithRemainder(
            item("10", "99"), Expr.literal("3"), into("99"), into("99"));
    assertStored("3", false, qr.get(0));
    assertStored("1", false, qr.get(1));
    qr =
        Arithmetic.COMPAT.divideWithRemainder(
            item("-7", "S9"),
            Expr.literal("2"),
            into("S9").rounded(Rounding.NEAREST_AWAY_FROM_ZERO),
            into("S9"));
    assertStored("-4", false, qr.get(0));
    assertStored("-1", false, qr.get(1));
    // an unsigned quotient item: the remainder uses the quotient with its sign
    qr =
        Arithmetic.COMPAT.divideWithRemainder(
            item("-75.387", "S9(2)V9(3)"),
            Expr.literal("6968.54"),
            into("9(9)V999"),
            into("S9(9)"));
    assertStored("0.010", false, qr.get(0));
    assertStored("-5", false, qr.get(1));
    Receiver unsignedBinary =
        Receiver.binary(NumericType.of("9V9(6)"), Trunc.BIN)
            .rounded(Rounding.NEAREST_AWAY_FROM_ZERO);
    qr =
        Arithmetic.COMPAT.divideWithRemainder(
            item("-22081", "S9(5)"), Expr.literal("6.39"), unsignedBinary, into("S9(10)V9(5)"));
    assertStored("3455.555556", false, qr.get(0));
    assertStored("0", false, qr.get(1));
    qr =
        Arithmetic.COMPAT.divideWithRemainder(
            item("500", "999"), Expr.literal("2"), into("9"), into("9"));
    assertTrue(qr.get(0).sizeError());
    assertTrue(qr.get(1).sizeError());
    qr =
        Arithmetic.COMPAT.divideWithRemainder(item("5", "9"), item("0", "9"), into("9"), into("9"));
    assertNull(qr.get(0).value());
  }

  @Test
  void powers() {
    Expr e =
        Expr.add(
            Expr.power(Expr.literal("2"), Expr.literal("3")),
            Expr.power(item("10", "99"), Expr.literal("0")));
    assertStored("9", false, compute(e, into("99")));
    assertStored(
        "0.5", false, compute(Expr.power(Expr.literal("2"), Expr.literal("-1")), into("9V9(5)")));
    // a data-name exponent: each product keeps dmax (here 1) decimal places: 3.6, then 6.8
    Expr steps = Expr.power(item("1.9", "9V9"), item("3", "9"));
    assertStored("6.8", false, compute(steps, into("99V9")));
    assertStored(
        "6.859", false, compute(Expr.power(item("1.9", "9V9"), Expr.literal("3")), into("99V999")));
    assertStored("-8", false, compute(Expr.power(item("-2", "S9"), item("3", "9")), into("S99")));
    // a fractional exponent is floating point
    assertStored(
        "1.41", false, compute(Expr.power(Expr.literal("2"), Expr.literal("0.5")), into("9V99")));
  }

  @Test
  void longIntermediateResults_areCutAsIbmDoes() {
    Expr big = item("999999999999999999", "9(18)");
    Stored s = compute(Expr.divide(Expr.multiply(big, big), big), into("99"));
    assertStored("98", true, s);
    Stored extend =
        Arithmetic.EXTEND.compute(Expr.divide(Expr.multiply(big, big), big), into("99")).get(0);
    assertStored("98", true, extend);
    assertEquals(31, Arithmetic.Precision.EXTEND.digits());
  }

  @Test
  void floatingPoint_andNegation() {
    assertStored(
        "0.30", false, compute(Expr.multiply(Expr.floating(0.1), Expr.literal("3")), into("9V99")));
    assertStored("-7", false, compute(Expr.negate(item("7", "9")), into("S9")));
    assertTrue(compute(Expr.divide(Expr.floating(1), Expr.literal("0")), into("9")).sizeError());
    assertFalse(compute(Expr.subtract(item("1", "9"), Expr.literal("+1")), into("9")).sizeError());
    assertThrows(
        IllegalArgumentException.class,
        () ->
            new Receiver(
                NumericType.of("9"), Receiver.Storage.BINARY_FULL, 3, Rounding.TRUNCATION));
  }
}
