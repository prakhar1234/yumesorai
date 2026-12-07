package com.yumesorai.cobol.runtime;

import java.math.BigDecimal;
import java.math.BigInteger;
import java.math.RoundingMode;

/** How a COBOL numeric item holds a value: decimal alignment, truncation, rounding, sign. */
public final class Decimals {

  private Decimals() {}

  /**
   * The value a numeric item holds after a MOVE: digits beyond {@code scale} are dropped (no
   * rounding), high-order digits beyond {@code digits} are dropped, and an unsigned item keeps the
   * absolute value.
   *
   * @param value the value moved
   * @param digits digit positions of the receiving item
   * @param scale digits after the decimal point (negative for {@code P} scaling on the right)
   * @param signed whether the receiving item is signed
   * @return the value as stored, with the item's scale
   */
  public static BigDecimal fit(BigDecimal value, int digits, int scale, boolean signed) {
    return truncateHigh(value.setScale(scale, RoundingMode.DOWN), digits, signed);
  }

  /**
   * Like {@link #fit} but rounds the dropped decimals (COBOL {@code ROUNDED}: half away from zero).
   */
  public static BigDecimal fitRounded(BigDecimal value, int digits, int scale, boolean signed) {
    return truncateHigh(value.setScale(scale, RoundingMode.HALF_UP), digits, signed);
  }

  /**
   * Whether the value fits the item without losing high-order digits (otherwise a COBOL arithmetic
   * statement raises {@code ON SIZE ERROR}).
   */
  public static boolean fitsWithoutSizeError(BigDecimal value, int digits, int scale) {
    BigInteger unscaled = value.setScale(scale, RoundingMode.DOWN).unscaledValue().abs();
    return unscaled.compareTo(BigInteger.TEN.pow(digits)) < 0;
  }

  /**
   * The item's digits as stored: the absolute unscaled value, zero-padded on the left to {@code
   * digits} characters.
   *
   * @param stored a value returned by {@link #fit}
   * @param digits digit positions of the item
   */
  public static String digitString(BigDecimal stored, int digits) {
    String s = stored.unscaledValue().abs().toString();
    if (s.length() > digits) {
      throw new IllegalArgumentException(
          "value " + stored + " has more than " + digits + " digits");
    }
    return "0".repeat(digits - s.length()) + s;
  }

  private static BigDecimal truncateHigh(BigDecimal scaled, int digits, boolean signed) {
    BigInteger unscaled = scaled.unscaledValue();
    BigInteger kept = unscaled.abs().mod(BigInteger.TEN.pow(digits));
    if (signed && unscaled.signum() < 0) {
      kept = kept.negate();
    }
    return new BigDecimal(kept, scaled.scale());
  }
}
