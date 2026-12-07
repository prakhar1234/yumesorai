package com.yumesorai.cobol.runtime;

import java.math.BigDecimal;
import java.math.BigInteger;

/**
 * Packed decimal ({@code COMP-3}, {@code PACKED-DECIMAL}): two digits per byte, the sign in the
 * last half-byte ({@code C} positive, {@code D} negative, {@code F} unsigned). The same bytes in
 * EBCDIC and ASCII files.
 */
public final class PackedDecimal {

  private PackedDecimal() {}

  /** Bytes the item takes: digits / 2 + 1. */
  public static int size(NumericType type) {
    return type.digits() / 2 + 1;
  }

  /** The bytes of {@code MOVE value TO item} (high-order digits and extra decimals dropped). */
  public static byte[] encode(BigDecimal value, NumericType type) {
    BigDecimal stored = type.fit(value);
    int size = size(type);
    String digits = Decimals.digitString(stored, size * 2 - 1);
    int sign;
    if (!type.signed()) {
      sign = 0xF;
    } else {
      sign = value.signum() < 0 ? 0xD : 0xC; // the sending item's sign, even for a zero result
    }
    byte[] out = new byte[size];
    for (int i = 0; i < size; i++) {
      int high = digits.charAt(2 * i) - '0';
      int low = i == size - 1 ? sign : digits.charAt(2 * i + 1) - '0';
      out[i] = (byte) (high << 4 | low);
    }
    return out;
  }

  /**
   * The value stored at {@code offset}. Signs {@code A}, {@code C}, {@code E}, {@code F} are
   * positive, {@code B} and {@code D} negative (as IBM reads them).
   *
   * @throws CobolDataException if a digit half-byte is above 9 or the sign half-byte below A
   */
  public static BigDecimal decode(byte[] data, int offset, NumericType type) {
    int size = size(type);
    StringBuilder digits = new StringBuilder(size * 2);
    for (int i = 0; i < size; i++) {
      int b = data[offset + i] & 0xFF;
      digits.append(nibble(b >> 4, offset + i));
      if (i < size - 1) {
        digits.append(nibble(b & 0x0F, offset + i));
      }
    }
    int sign = data[offset + size - 1] & 0x0F;
    if (sign < 0xA) {
      throw new CobolDataException(
          String.format("sign half-byte 0x%X at offset %d is not A-F", sign, offset + size - 1));
    }
    BigInteger unscaled = new BigInteger(digits.toString());
    if (type.signed() && (sign == 0xB || sign == 0xD)) {
      unscaled = unscaled.negate();
    }
    return new BigDecimal(unscaled, type.scale());
  }

  /** Whether the bytes are a valid packed value (the COBOL {@code NUMERIC} class test). */
  public static boolean isNumeric(byte[] data, int offset, NumericType type) {
    try {
      decode(data, offset, type);
      return true;
    } catch (CobolDataException e) {
      return false;
    }
  }

  private static char nibble(int n, int at) {
    if (n > 9) {
      throw new CobolDataException(
          String.format("digit half-byte 0x%X at offset %d is not 0-9", n, at));
    }
    return (char) ('0' + n);
  }
}
