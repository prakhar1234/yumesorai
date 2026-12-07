package com.yumesorai.cobol.runtime;

/**
 * An arithmetic statement without {@code ON SIZE ERROR} that has no result, such as a division by
 * zero (IBM ends the program with a decimal-divide exception, ABEND S0CB).
 */
public class CobolArithmeticException extends RuntimeException {

  private static final long serialVersionUID = 1L;

  /** An arithmetic error with a message that says what had no result. */
  public CobolArithmeticException(String message) {
    super(message);
  }
}
