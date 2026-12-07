package com.yumesorai.cobol.runtime;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.yumesorai.cobol.runtime.BinaryInteger.Trunc;
import com.yumesorai.cobol.runtime.FloatingPoint.Format;
import com.yumesorai.cobol.runtime.ZonedDecimal.Encoding;
import com.yumesorai.cobol.runtime.ZonedDecimal.SignPosition;
import java.math.BigDecimal;
import java.nio.ByteOrder;
import java.util.HexFormat;
import org.junit.jupiter.api.Test;

class CodecTest {

  private static final HexFormat HEX = HexFormat.of().withUpperCase();

  private static byte[] hex(String s) {
    return HEX.parseHex(s.replace(" ", ""));
  }

  private static BigDecimal dec(String s) {
    return new BigDecimal(s);
  }

  @Test
  void zonedEbcdic_signsInTheZoneOfTheLastDigit() {
    NumericType s3 = NumericType.of("S9(3)");
    assertArrayEquals(
        hex("F1 F2 C3"),
        ZonedDecimal.encode(dec("123"), s3, SignPosition.TRAILING, Encoding.EBCDIC));
    assertArrayEquals(
        hex("F1 F2 D3"),
        ZonedDecimal.encode(dec("-123"), s3, SignPosition.TRAILING, Encoding.EBCDIC));
    assertArrayEquals(
        hex("F1 F2 F3"),
        ZonedDecimal.encode(
            dec("-123"), NumericType.of("9(3)"), SignPosition.TRAILING, Encoding.EBCDIC));
    assertArrayEquals(
        hex("D1 F2 F3"),
        ZonedDecimal.encode(dec("-123"), s3, SignPosition.LEADING, Encoding.EBCDIC));
    assertArrayEquals(
        hex("60 F1 F2 F3"),
        ZonedDecimal.encode(dec("-123"), s3, SignPosition.LEADING_SEPARATE, Encoding.EBCDIC));
    assertArrayEquals(
        hex("F1 F2 F3 4E"),
        ZonedDecimal.encode(dec("123"), s3, SignPosition.TRAILING_SEPARATE, Encoding.EBCDIC));
  }

  @Test
  void zonedEbcdic_isTheEbcdicFormOfTheOverpunchLetters() {
    NumericType t = NumericType.of("S9(5)V99");
    for (String v : new String[] {"-12.34", "0", "987.6", "-0.05", "99999.99"}) {
      byte[] ebcdic = ZonedDecimal.encode(dec(v), t, SignPosition.TRAILING, Encoding.EBCDIC);
      byte[] ascii =
          ZonedDecimal.encode(dec(v), t, SignPosition.TRAILING, Encoding.ASCII_OVERPUNCH);
      assertEquals(
          CodePage.LATIN_1.decode(ascii, 0, ascii.length),
          CodePage.EBCDIC_037.decode(ebcdic, 0, ebcdic.length));
    }
  }

  @Test
  void zonedAscii_gnuCobolForms() {
    NumericType s3 = NumericType.of("S9(3)");
    assertEquals(
        "12s",
        new String(
            ZonedDecimal.encode(dec("-123"), s3, SignPosition.TRAILING, Encoding.ASCII_NATIVE),
            CodePage.LATIN_1.charset()));
    assertEquals(
        "12L",
        new String(
            ZonedDecimal.encode(dec("-123"), s3, SignPosition.TRAILING, Encoding.ASCII_OVERPUNCH),
            CodePage.LATIN_1.charset()));
    assertEquals(
        "12}",
        new String(
            ZonedDecimal.encode(dec("-120"), s3, SignPosition.TRAILING, Encoding.ASCII_OVERPUNCH),
            CodePage.LATIN_1.charset()));
  }

  @Test
  void zoned_decodesWhatItEncodes_andRejectsBadData() {
    NumericType t = NumericType.of("S9(7)V99");
    for (Encoding e : Encoding.values()) {
      for (SignPosition p : SignPosition.values()) {
        byte[] b = ZonedDecimal.encode(dec("-1234.56"), t, p, e);
        assertEquals(0, dec("-1234.56").compareTo(ZonedDecimal.decode(b, 0, t, p, e)));
      }
    }
    byte[] spaces = hex("40 40 40");
    assertFalse(
        ZonedDecimal.isNumeric(
            spaces, 0, NumericType.of("S9(3)"), SignPosition.TRAILING, Encoding.EBCDIC));
    CobolDataException ex =
        assertThrows(
            CobolDataException.class,
            () ->
                ZonedDecimal.decode(
                    spaces, 0, NumericType.of("S9(3)"), SignPosition.TRAILING, Encoding.EBCDIC));
    assertTrue(ex.getMessage().contains("0x40 at offset 0"));
  }

  @Test
  void packed_ibmExamples() {
    assertArrayEquals(hex("12 3C"), PackedDecimal.encode(dec("123"), NumericType.of("S9(3)")));
    assertArrayEquals(hex("12 3D"), PackedDecimal.encode(dec("-123"), NumericType.of("S9(3)")));
    assertArrayEquals(hex("01 23 4F"), PackedDecimal.encode(dec("1234"), NumericType.of("9(4)")));
    assertArrayEquals(
        hex("00 01 23 45 6D"), PackedDecimal.encode(dec("-1234.567"), NumericType.of("S9(7)V99")));
    assertEquals(3, PackedDecimal.size(NumericType.of("9(4)")));
    assertEquals(
        0,
        dec("-12.5")
            .compareTo(PackedDecimal.decode(hex("01 25 0D"), 0, NumericType.of("S9(3)V99"))));
    assertEquals(
        0,
        dec("12.5")
            .compareTo(PackedDecimal.decode(hex("01 25 0F"), 0, NumericType.of("S9(3)V99"))));
    assertFalse(PackedDecimal.isNumeric(hex("1A 3C"), 0, NumericType.of("S9(3)")));
    assertFalse(PackedDecimal.isNumeric(hex("12 35"), 0, NumericType.of("S9(3)")));
  }

  @Test
  void binary_truncationAndByteOrder() {
    NumericType u4 = NumericType.of("9(4)");
    assertArrayEquals(hex("09 29"), BinaryInteger.encode(dec("12345"), u4, Trunc.STD));
    assertArrayEquals(hex("30 39"), BinaryInteger.encode(dec("12345"), u4, Trunc.BIN));
    assertArrayEquals(
        hex("FF FE"), BinaryInteger.encode(dec("-2"), NumericType.of("S9(4)"), Trunc.STD));
    assertArrayEquals(
        hex("FE FF"),
        BinaryInteger.encode(
            dec("-2"), NumericType.of("S9(4)"), 2, ByteOrder.LITTLE_ENDIAN, Trunc.BIN));
    assertEquals(8, BinaryInteger.size(NumericType.of("S9(18)")));
    assertEquals(
        0, dec("-25536").compareTo(BinaryInteger.decode(hex("9C 40"), 0, NumericType.of("S9(4)"))));
    assertEquals(
        0,
        dec("400.00")
            .compareTo(BinaryInteger.decode(hex("00 00 9C 40"), 0, NumericType.of("9(7)V99"))));
  }

  @Test
  void hexFloat_ibmExamples() {
    assertArrayEquals(hex("41 10 00 00"), FloatingPoint.encode(1.0, 4, Format.IBM_HEX));
    assertArrayEquals(hex("C2 76 A0 00"), FloatingPoint.encode(-118.625, 4, Format.IBM_HEX));
    assertArrayEquals(hex("41 10 00 00 00 00 00 00"), FloatingPoint.encode(1.0, 8, Format.IBM_HEX));
    assertEquals(-118.625, FloatingPoint.decode(hex("C2 76 A0 00"), 0, 4, Format.IBM_HEX));
    for (double v : new double[] {0.1, -3.5e-20, 123456.789, 7.2e75, 1e-78}) {
      double back =
          FloatingPoint.decode(FloatingPoint.encode(v, 8, Format.IBM_HEX), 0, 8, Format.IBM_HEX);
      assertEquals(v, back, Math.abs(v) * 1e-15);
    }
    assertThrows(CobolDataException.class, () -> FloatingPoint.encode(1e80, 8, Format.IBM_HEX));
    assertEquals(
        2.5,
        FloatingPoint.decode(
            FloatingPoint.encode(2.5, 8, Format.IEEE_LITTLE_ENDIAN),
            0,
            8,
            Format.IEEE_LITTLE_ENDIAN));
    assertEquals(
        2.5f,
        FloatingPoint.decode(
            FloatingPoint.encode(2.5, 4, Format.IEEE_BIG_ENDIAN), 0, 4, Format.IEEE_BIG_ENDIAN));
  }

  @Test
  void codePage_ebcdicLetters() {
    assertArrayEquals(hex("C1 C2 40 F1"), CodePage.EBCDIC_037.encode("AB 1"));
    assertEquals((byte) 0x9F, CodePage.EBCDIC_1140.code('€'));
    assertEquals("AB 1", CodePage.EBCDIC_037.decode(hex("C1 C2 40 F1"), 0, 4));
    assertThrows(CobolDataException.class, () -> CodePage.EBCDIC_037.encode("€"));
  }

  @Test
  void move_storedItemsKeepTheSendingSign_editedZeroIsPositive() {
    assertArrayEquals(hex("0D"), PackedDecimal.encode(dec("-0.5"), NumericType.of("S9")));
    assertArrayEquals(
        hex("F0 F0 F0 D0"),
        ZonedDecimal.encode(
            dec("-0.2"), NumericType.of("S9(4)"), SignPosition.TRAILING, Encoding.EBCDIC));
    assertArrayEquals(
        hex("0C"), PackedDecimal.encode(dec("-0"), NumericType.of("S9")), "-0 is zero: positive");
    // an edited zero is shown as positive, whatever the sign of the value moved
    assertEquals(" 0.00", NumericEditor.format(dec("-0.001"), "-9.99"));
    assertEquals("  +00", NumericEditor.format(dec("-0.3"), "+++99"));
    assertEquals("    0.0  ", NumericEditor.format(dec("-0.09"), "ZZZZ9.9CR"));
  }
}
