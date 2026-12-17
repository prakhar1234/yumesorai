package com.yumesorai.cobol.runtime;

import java.math.BigDecimal;

/**
 * The value range of a numeric item: digit positions, decimals and sign ({@code S9(7)V99} is 9
 * digits, scale 2, signed).
 *
 * @param digits digit positions (1 to 38)
 * @param scale digits after the decimal point; negative for {@code P} scaling on the right
 * @param signed whether the item has a sign
 */
public record NumericType(int digits, int scale, boolean signed) {

  /** Checks the digit count. */
  public NumericType {
    if (digits < 1 || digits > 38) {
      throw new IllegalArgumentException("digits must be 1 to 38, not " + digits);
    }
  }

  /** The numeric type of a numeric PICTURE ({@code S9(5)V99}). */
  public static NumericType of(Pic pic) {
    if (pic.category() != Pic.Category.NUMERIC) {
      throw new IllegalArgumentException("not a numeric PICTURE: " + pic.symbols());
    }
    return new NumericType(pic.digits(), pic.scale(), pic.signed());
  }

  /** The numeric type of a numeric PICTURE string. */
  public static NumericType of(String picture) {
    return of(Pic.parse(picture));
  }

  /** The value this item holds after {@code MOVE value} (see {@link Decimals#fit}). */
  public BigDecimal fit(BigDecimal value) {
    return Decimals.fit(value, digits, scale, signed);
  }
}
