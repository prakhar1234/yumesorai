package com.yumesorai.cobol.runtime;

import java.math.BigDecimal;
import java.math.BigInteger;

/**
 * Zoned decimal: numeric DISPLAY items ({@code PIC S9(5)V99} without a USAGE), one byte per digit.
 */
public final class ZonedDecimal {

  /** Where the sign is kept. */
  public enum SignPosition {
    /** Combined with the last digit (the default). */
    TRAILING,
    /** Combined with the first digit ({@code SIGN LEADING}). */
    LEADING,
    /** An extra {@code +} or {@code -} byte after the digits ({@code SIGN TRAILING SEPARATE}). */
    TRAILING_SEPARATE,
    /** An extra {@code +} or {@code -} byte before the digits ({@code SIGN LEADING SEPARATE}). */
    LEADING_SEPARATE;

    boolean separate() {
      return this == TRAILING_SEPARATE || this == LEADING_SEPARATE;
    }

    boolean leading() {
      return this == LEADING || this == LEADING_SEPARATE;
    }
  }

  /** How digits and a combined sign are written. */
  public enum Encoding {
    /**
     * EBCDIC (mainframe files): digits {@code F0}-{@code F9}; the sign digit has zone {@code C}
     * (positive) or {@code D} (negative), or {@code F} if the item is unsigned.
     */
    EBCDIC,
    /**
     * ASCII as converted from EBCDIC: the sign digit is {@code {} or {@code A}-{@code I} (positive)
     * and {@code }} or {@code J}-{@code R} (negative). GnuCOBOL with {@code -fsign=EBCDIC}.
     */
    ASCII_OVERPUNCH,
    /**
     * ASCII as GnuCOBOL and Micro Focus write it: a positive sign digit stays a digit, a negative
     * one is {@code 0x70} + digit ({@code p}-{@code y}).
     */
    ASCII_NATIVE
  }

  private static final String POSITIVE_PUNCH = "{ABCDEFGHI";
  private static final String NEGATIVE_PUNCH = "}JKLMNOPQR";
  private static final int[] NO_DIGIT = {};

  private ZonedDecimal() {}

  /** Bytes the item takes. */
  public static int size(NumericType type, SignPosition position) {
    return type.digits() + (type.signed() && position.separate() ? 1 : 0);
  }

  /**
   * The bytes of {@code MOVE value TO item} (high-order digits and extra decimals dropped).
   *
   * @param value the value moved
   * @param type the item's digits, scale and sign
   * @param position where the sign is kept
   * @param encoding EBCDIC or one of the ASCII forms
   */
  public static byte[] encode(
      BigDecimal value, NumericType type, SignPosition position, Encoding encoding) {
    BigDecimal stored = type.fit(value);
    String digits = Decimals.digitString(stored, type.digits());
    // COBOL MOVE: the sign of the sending item, even when the digits left are all zero
    boolean negative = value.signum() < 0;
    boolean separate = type.signed() && position.separate();
    byte[] out = new byte[size(type, position)];
    int start = separate && position.leading() ? 1 : 0;
    for (int i = 0; i < digits.length(); i++) {
      out[start + i] = digit(digits.charAt(i) - '0', encoding);
    }
    if (separate) {
      int at = position.leading() ? 0 : out.length - 1;
      out[at] = signByte(negative, encoding);
    } else if (type.signed()) {
      int at = position.leading() ? 0 : out.length - 1;
      out[at] = punch(digits.charAt(at) - '0', negative, encoding);
    }
    return out;
  }

  /**
   * The value stored at {@code offset}.
   *
   * @throws CobolDataException if a byte is not a valid digit or sign for the encoding
   */
  public static BigDecimal decode(
      byte[] data, int offset, NumericType type, SignPosition position, Encoding encoding) {
    boolean separate = type.signed() && position.separate();
    int start = offset + (separate && position.leading() ? 1 : 0);
    int signAt = position.leading() ? start : start + type.digits() - 1;
    boolean negative = false;
    StringBuilder digits = new StringBuilder(type.digits());
    for (int i = 0; i < type.digits(); i++) {
      int b = data[start + i] & 0xFF;
      int at = start + i;
      if (at == signAt && !separate) {
        int[] digitAndSign = unpunch(b, encoding, at);
        digits.append((char) ('0' + digitAndSign[0]));
        negative = digitAndSign[1] < 0;
      } else {
        digits.append((char) ('0' + plainDigit(b, encoding, at)));
      }
    }
    if (separate) {
      int at = position.leading() ? offset : offset + type.digits();
      negative = separateSign(data[at] & 0xFF, encoding, at);
    }
    BigInteger unscaled = new BigInteger(digits.toString());
    if (negative && type.signed()) {
      unscaled = unscaled.negate();
    }
    return new BigDecimal(unscaled, type.scale());
  }

  /** Whether the bytes are a valid value (the COBOL {@code NUMERIC} class test). */
  public static boolean isNumeric(
      byte[] data, int offset, NumericType type, SignPosition position, Encoding encoding) {
    try {
      decode(data, offset, type, position, encoding);
      return true;
    } catch (CobolDataException e) {
      return false;
    }
  }

  private static byte digit(int d, Encoding encoding) {
    return (byte) (encoding == Encoding.EBCDIC ? 0xF0 | d : '0' + d);
  }

  private static byte punch(int d, boolean negative, Encoding encoding) {
    return switch (encoding) {
      case EBCDIC -> (byte) ((negative ? 0xD0 : 0xC0) | d);
      case ASCII_OVERPUNCH -> (byte) (negative ? NEGATIVE_PUNCH : POSITIVE_PUNCH).charAt(d);
      case ASCII_NATIVE -> (byte) (negative ? 0x70 + d : '0' + d);
    };
  }

  private static byte signByte(boolean negative, Encoding encoding) {
    if (encoding == Encoding.EBCDIC) {
      return (byte) (negative ? 0x60 : 0x4E);
    }
    return (byte) (negative ? '-' : '+');
  }

  private static int plainDigit(int b, Encoding encoding, int at) {
    int d;
    if (encoding == Encoding.EBCDIC) {
      d = (b & 0xF0) == 0xF0 ? b & 0x0F : -1;
    } else {
      d = b - '0';
    }
    if (d < 0 || d > 9) {
      throw invalid(b, at, "a digit");
    }
    return d;
  }

  /** Digit and sign (1 positive, -1 negative) of a sign digit. */
  private static int[] unpunch(int b, Encoding encoding, int at) {
    int[] result =
        switch (encoding) {
          case EBCDIC -> unpunchEbcdic(b);
          case ASCII_OVERPUNCH -> unpunchLetters(b);
          case ASCII_NATIVE -> unpunchNative(b);
        };
    if (result.length == 0) {
      throw invalid(b, at, "a signed digit");
    }
    return result;
  }

  private static int[] unpunchEbcdic(int b) {
    int zone = b >> 4;
    int d = b & 0x0F;
    if (d > 9 || zone < 0xA) {
      return NO_DIGIT;
    }
    return new int[] {d, zone == 0xB || zone == 0xD ? -1 : 1};
  }

  private static int[] unpunchLetters(int b) {
    int p = POSITIVE_PUNCH.indexOf(b);
    int n = NEGATIVE_PUNCH.indexOf(b);
    if (p >= 0) {
      return new int[] {p, 1};
    } else if (n >= 0) {
      return new int[] {n, -1};
    }
    return b >= '0' && b <= '9' ? new int[] {b - '0', 1} : NO_DIGIT;
  }

  private static int[] unpunchNative(int b) {
    if (b >= 0x70 && b <= 0x79) {
      return new int[] {b - 0x70, -1};
    }
    return b >= '0' && b <= '9' ? new int[] {b - '0', 1} : NO_DIGIT;
  }

  private static boolean separateSign(int b, Encoding encoding, int at) {
    int minus = encoding == Encoding.EBCDIC ? 0x60 : '-';
    int plus = encoding == Encoding.EBCDIC ? 0x4E : '+';
    if (b != minus && b != plus) {
      throw invalid(b, at, "a + or - sign");
    }
    return b == minus;
  }

  private static CobolDataException invalid(int b, int at, String expected) {
    return new CobolDataException(
        String.format("byte 0x%02X at offset %d is not %s", b, at, expected));
  }
}
