package com.yumesorai.cobol.runtime;

/**
 * Stored bytes that are not valid for the item (the condition IBM reports as a data exception,
 * ABEND S0C7), or a value the item cannot hold.
 */
public class CobolDataException extends RuntimeException {

  private static final long serialVersionUID = 1L;

  /** An invalid-data error with a message that names the item's bytes and position. */
  public CobolDataException(String message) {
    super(message);
  }
}
