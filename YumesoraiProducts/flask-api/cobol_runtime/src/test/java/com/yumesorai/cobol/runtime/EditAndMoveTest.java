package com.yumesorai.cobol.runtime;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class EditAndMoveTest {

  private static String edit(String picture, String value) {
    return NumericEditor.format(new BigDecimal(value), picture);
  }

  @Test
  void pic_parsesCategoriesDigitsAndScale() {
    Pic p = Pic.parse("PIC S9(7)V99");
    assertEquals(Pic.Category.NUMERIC, p.category());
    assertEquals(9, p.digits());
    assertEquals(2, p.scale());
    assertTrue(p.signed());
    assertEquals(-3, Pic.parse("999PPP").scale());
    assertEquals(6, Pic.parse("PPP999").scale());
    assertEquals(Pic.Category.ALPHANUMERIC, Pic.parse("PICTURE IS X(10)").category());
    assertEquals(Pic.Category.ALPHABETIC, Pic.parse("A(3)").category());
    assertEquals(Pic.Category.ALPHANUMERIC_EDITED, Pic.parse("XXBXX").category());
    assertEquals(Pic.Category.NATIONAL, Pic.parse("N(4)").category());
    Pic e = Pic.parse("$$,$$9.99CR");
    assertEquals(Pic.Category.NUMERIC_EDITED, e.category());
    assertEquals(11, e.length());
    assertEquals(6, e.digits());
    assertEquals(2, e.scale());
    assertTrue(e.isNumeric());
    assertFalse(Pic.parse("X").isNumeric());
    assertThrows(IllegalArgumentException.class, () -> Pic.parse("X(0)"));
    assertThrows(IllegalArgumentException.class, () -> Pic.parse("(3)"));
  }

  @Test
  void decimals_moveTruncatesWithoutRounding() {
    assertEquals(new BigDecimal("234.56"), Decimals.fit(new BigDecimal("1234.567"), 5, 2, true));
    assertEquals(new BigDecimal("234.56"), Decimals.fit(new BigDecimal("-1234.567"), 5, 2, false));
    assertEquals(
        new BigDecimal("-234.57"), Decimals.fitRounded(new BigDecimal("-234.565"), 5, 2, true));
    assertEquals(
        0, new BigDecimal("12000").compareTo(Decimals.fit(new BigDecimal("12345"), 3, -3, false)));
    assertFalse(Decimals.fitsWithoutSizeError(new BigDecimal("1000"), 3, 0));
    assertTrue(Decimals.fitsWithoutSizeError(new BigDecimal("999.99"), 3, 0));
    assertEquals("00042", Decimals.digitString(new BigDecimal("-0.42"), 5));
  }

  @Test
  void editing_ibmZeroSuppressionExamples() {
    assertEquals("****.**", edit("****.**", "0"));
    assertEquals("       ", edit("ZZZZ.ZZ", "0"));
    assertEquals("    .00", edit("ZZZZ.99", "0"));
    assertEquals("****.00", edit("****.99", "0"));
    assertEquals("  00.00", edit("ZZ99.99", "0"));
    assertEquals("  123.00+", edit("Z,ZZZ.ZZ+", "123"));
    assertEquals("**123.00-", edit("*,***.**+", "-123"));
    assertEquals("****12,345.67", edit("**,***,***.**", "12345.67"));
  }

  @Test
  void editing_ibmFloatingInsertionExamples() {
    assertEquals("   $.12", edit("$$$$.99", ".123"));
    assertEquals("  $0.12", edit("$$$9.99", ".12"));
    assertEquals("   $1,234.56", edit("$,$$$,999.99", "-1234.56"));
    assertEquals(" -123,456.78", edit("+,+++,999.99", "-123456.789"));
    assertEquals("$1,234,567.00CR", edit("$$,$$$,$$$.99CR", "-1234567"));
    assertEquals("              ", edit("++,+++,+++.+++", "0"));
    assertEquals("  -5", edit("---9", "-5"));
    assertEquals("   5", edit("---9", "5"));
    assertEquals("  -5", edit("++++", "-5"));
    assertEquals("$-7", edit("$++", "-7"));
    assertEquals(" $5+", edit("$$$+", "5.2"));
    assertEquals("  +.5", edit("+++.+", "0.5"));
    assertEquals(" -7.0", edit("+++.+", "-7"));
    assertEquals("$    -.2", edit("$+B+++.+", "-0.2"));
  }

  @Test
  void editing_fixedInsertionAndOptions() {
    assertEquals("$   12,345.67  ", edit("$Z,ZZZ,ZZZ.ZZCR", "12345.67"));
    assertEquals("12/31/99", edit("99/99/99", "123199"));
    assertEquals("1 234", edit("9B999", "1234"));
    assertEquals("-  5", edit("-ZZ9", "-5"));
    assertEquals("  5 DB", edit("ZZ9BDB", "-5"));
    assertEquals("12.0", edit("99.9", "12.04"));
    Pic comma = Pic.parse("ZZ.ZZ9,99", true);
    assertEquals(
        " 1.234,50",
        NumericEditor.format(
            new BigDecimal("1234.5"), comma, new NumericEditor.Options('$', true, false)));
    assertEquals(
        "     ",
        NumericEditor.format(
            BigDecimal.ZERO, Pic.parse("99.99"), new NumericEditor.Options('$', false, true)));
    assertEquals(
        "£12.00",
        NumericEditor.format(
            new BigDecimal("12"),
            Pic.parse("$99.99"),
            new NumericEditor.Options('£', false, false)));
    assertThrows(IllegalArgumentException.class, () -> edit("9(5)", "1"));
  }

  @Test
  void moves_alphanumericRules() {
    assertEquals("AB   ", Moves.alphanumeric("AB", 5, false));
    assertEquals("   AB", Moves.alphanumeric("AB", 5, true));
    assertEquals("ABC", Moves.alphanumeric("ABCDE", 3, false));
    assertEquals("CDE", Moves.alphanumeric("ABCDE", 3, true));
    assertEquals(
        "00150 ",
        Moves.numericToAlphanumeric(new BigDecimal("-1.5"), NumericType.of("S9(3)V99"), 6, false));
    assertEquals(
        new BigDecimal("345.00"), Moves.alphanumericToNumeric("12345", NumericType.of("9(3)V99")));
    assertThrows(
        CobolDataException.class,
        () -> Moves.alphanumericToNumeric("12 4", NumericType.of("9(4)")));
    assertEquals("AB CD0", Moves.alphanumericEdited("ABCD", Pic.parse("XXBXX0")));
  }
}
