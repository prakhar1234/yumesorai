package com.yumesorai.cobol.runtime;

import java.math.BigDecimal;

/**
 * The outcome of an arithmetic statement for one receiver.
 *
 * <p>Translated code with {@code ON SIZE ERROR} leaves the receiver unchanged when {@link
 * #sizeError()} is true; code without it stores {@link #valueWithoutHandler()}, as IBM does.
 *
 * @param value the value to store: the result, or after a size error the result with its high-order
 *     digits cut off; {@code null} when there is no result (division by zero)
 * @param sizeError whether the result does not fit the receiver, needed rounding under {@code
 *     ROUNDED MODE IS PROHIBITED}, or could not be computed
 */
public record Stored(BigDecimal value, boolean sizeError) {

  /** A result that fits. */
  static Stored value(BigDecimal value) {
    return new Stored(value, false);
  }

  /** A result that does not fit; {@code cut} is what an IBM program without a handler stores. */
  static Stored sizeError(BigDecimal cut) {
    return new Stored(cut, true);
  }

  /** No result: division by zero, or zero to the power zero. */
  static Stored noResult() {
    return new Stored(null, true);
  }

  /**
   * The value an IBM program without {@code ON SIZE ERROR} stores.
   *
   * @throws CobolArithmeticException when there is no result (IBM ends the program with a
   *     decimal-divide exception)
   */
  public BigDecimal valueWithoutHandler() {
    if (value == null) {
      throw new CobolArithmeticException("division by zero (or zero to the power zero)");
    }
    return value;
  }
}
