package com.yumesorai.cobol.runtime;

import java.math.BigDecimal;
import java.math.BigInteger;
import java.math.RoundingMode;
import java.nio.ByteOrder;

/**
 * Binary items ({@code COMP}, {@code COMP-4}, {@code BINARY}, {@code COMP-5}): a two's-complement
 * integer of 2, 4 or 8 bytes holding the unscaled value. IBM mainframes store them big-endian.
 */
public final class BinaryInteger {

  /** How a value too large for the PICTURE is stored (IBM compiler option {@code TRUNC}). */
  public enum Trunc {
    /**
     * Cut to the PICTURE's digits ({@code TRUNC(STD)}, IBM's default for {@code COMP}/{@code
     * BINARY}).
     */
    STD,
    /** Cut only to the field's bytes ({@code TRUNC(BIN)}, and always for {@code COMP-5}). */
    BIN
  }

  private BinaryInteger() {}

  /** IBM sizes: 2 bytes for 1-4 digits, 4 for 5-9, 8 for 10-18. */
  public static int size(NumericType type) {
    if (type.digits() > 18) {
      throw new IllegalArgumentException("binary items hold at most 18 digits");
    }
    if (type.digits() <= 4) {
      return 2;
    }
    return type.digits() <= 9 ? 4 : 8;
  }

  /** Big-endian bytes of {@code MOVE value TO item}, IBM size. */
  public static byte[] encode(BigDecimal value, NumericType type, Trunc trunc) {
    return encode(value, type, size(type), ByteOrder.BIG_ENDIAN, trunc);
  }

  /**
   * The bytes of {@code MOVE value TO item}.
   *
   * @param value the value moved (extra decimals are dropped)
   * @param type the item's digits, scale and sign
   * @param size bytes (1, 2, 4 or 8)
   * @param order byte order (big-endian on IBM mainframes)
   * @param trunc whether the value is cut to the PICTURE's digits or only to the bytes
   */
  public static byte[] encode(
      BigDecimal value, NumericType type, int size, ByteOrder order, Trunc trunc) {
    BigInteger unscaled;
    if (trunc == Trunc.STD) {
      unscaled = type.fit(value).unscaledValue();
    } else {
      unscaled = value.setScale(type.scale(), RoundingMode.DOWN).unscaledValue();
      if (!type.signed()) {
        unscaled = unscaled.abs();
      }
    }
    BigInteger modulus = BigInteger.ONE.shiftLeft(8 * size);
    BigInteger wrapped = unscaled.mod(modulus);
    byte[] out = new byte[size];
    for (int i = 0; i < size; i++) {
      int b = wrapped.shiftRight(8 * i).intValue() & 0xFF;
      out[order == ByteOrder.BIG_ENDIAN ? size - 1 - i : i] = (byte) b;
    }
    return out;
  }

  /** The value stored at {@code offset}: big-endian, IBM size. */
  public static BigDecimal decode(byte[] data, int offset, NumericType type) {
    return decode(data, offset, type, size(type), ByteOrder.BIG_ENDIAN);
  }

  /**
   * The value stored at {@code offset}: two's complement if the item is signed, otherwise unsigned.
   */
  public static BigDecimal decode(
      byte[] data, int offset, NumericType type, int size, ByteOrder order) {
    byte[] big = new byte[size];
    for (int i = 0; i < size; i++) {
      big[i] = data[offset + (order == ByteOrder.BIG_ENDIAN ? i : size - 1 - i)];
    }
    BigInteger unscaled = type.signed() ? new BigInteger(big) : new BigInteger(1, big);
    return new BigDecimal(unscaled, type.scale());
  }
}
