package com.yumesorai.cobol.runtime;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;

/**
 * Floating-point items: {@code COMP-1} (4 bytes) and {@code COMP-2} (8 bytes).
 *
 * <p>IBM Enterprise COBOL stores them in IBM hexadecimal floating point (HFP): a sign bit, a 7-bit
 * exponent of 16 biased by 64, and a 24-bit (single) or 56-bit (double) fraction; value = fraction
 * &times; 16<sup>exponent - 64</sup>. GnuCOBOL and most other compilers use IEEE 754.
 */
public final class FloatingPoint {

  /** How the bytes are laid out. */
  public enum Format {
    /** IBM hexadecimal floating point, big-endian (IBM mainframes). */
    IBM_HEX,
    /** IEEE 754, big-endian. */
    IEEE_BIG_ENDIAN,
    /** IEEE 754, little-endian (GnuCOBOL on x86). */
    IEEE_LITTLE_ENDIAN
  }

  private FloatingPoint() {}

  /**
   * The bytes of a value.
   *
   * @param value the value; HFP drops fraction bits that do not fit (truncation, as a conversion
   *     without rounding)
   * @param size 4 ({@code COMP-1}) or 8 ({@code COMP-2})
   * @param format IBM HFP or IEEE
   * @throws CobolDataException if the value is not finite or is too large for HFP
   */
  public static byte[] encode(double value, int size, Format format) {
    checkSize(size);
    if (format == Format.IBM_HEX) {
      return encodeHex(value, size);
    }
    ByteBuffer buf =
        ByteBuffer.allocate(size)
            .order(
                format == Format.IEEE_BIG_ENDIAN ? ByteOrder.BIG_ENDIAN : ByteOrder.LITTLE_ENDIAN);
    if (size == 4) {
      buf.putFloat((float) value);
    } else {
      buf.putDouble(value);
    }
    return buf.array();
  }

  /** The value stored at {@code offset}. */
  public static double decode(byte[] data, int offset, int size, Format format) {
    checkSize(size);
    if (format == Format.IBM_HEX) {
      return decodeHex(data, offset, size);
    }
    ByteBuffer buf =
        ByteBuffer.wrap(data, offset, size)
            .order(
                format == Format.IEEE_BIG_ENDIAN ? ByteOrder.BIG_ENDIAN : ByteOrder.LITTLE_ENDIAN);
    return size == 4 ? buf.getFloat() : buf.getDouble();
  }

  private static void checkSize(int size) {
    if (size != 4 && size != 8) {
      throw new IllegalArgumentException("floating-point items are 4 or 8 bytes, not " + size);
    }
  }

  private static byte[] encodeHex(double value, int size) {
    if (Double.isNaN(value) || Double.isInfinite(value)) {
      throw new CobolDataException("HFP has no NaN or infinity: " + value);
    }
    byte[] out = new byte[size];
    if (value == 0.0) {
      return out;
    }
    int fractionBits = size == 4 ? 24 : 56;
    long bits = Double.doubleToRawLongBits(Math.abs(value));
    int biased = (int) (bits >>> 52);
    long mantissa = bits & ((1L << 52) - 1);
    int exp2;
    if (biased == 0) {
      exp2 = -1074; // subnormal: value = mantissa * 2^-1074
    } else {
      mantissa |= 1L << 52;
      exp2 = biased - 1075;
    }
    int bitLength = 64 - Long.numberOfLeadingZeros(mantissa);
    // value = mantissa * 2^exp2; find e with 1/16 <= value / 16^e < 1
    int top = exp2 + bitLength; // value in [2^(top-1), 2^top)
    int e = Math.floorDiv(top + 3, 4);
    int shift = fractionBits - 4 * e + exp2; // fraction = mantissa * 2^shift
    long fraction = shift >= 0 ? mantissa << shift : mantissa >>> -shift;
    int characteristic = e + 64;
    if (characteristic > 127) {
      throw new CobolDataException("value too large for IBM floating point: " + value);
    }
    if (characteristic < 0 || fraction == 0) {
      return out; // underflow: zero
    }
    long word = (long) characteristic << fractionBits | fraction;
    if (value < 0) {
      word |= 1L << (fractionBits + 7);
    }
    for (int i = 0; i < size; i++) {
      out[size - 1 - i] = (byte) (word >>> (8 * i));
    }
    return out;
  }

  private static double decodeHex(byte[] data, int offset, int size) {
    int fractionBits = size == 4 ? 24 : 56;
    long word = 0;
    for (int i = 0; i < size; i++) {
      word = word << 8 | (data[offset + i] & 0xFF);
    }
    boolean negative = (word >>> (fractionBits + 7) & 1) == 1;
    int characteristic = (int) (word >>> fractionBits & 0x7F);
    long fraction = word & ((1L << fractionBits) - 1);
    double magnitude = Math.scalb((double) fraction, 4 * (characteristic - 64) - fractionBits);
    return negative ? -magnitude : magnitude;
  }
}
