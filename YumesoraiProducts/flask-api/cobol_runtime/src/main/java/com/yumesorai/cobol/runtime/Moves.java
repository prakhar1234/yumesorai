package com.yumesorai.cobol.runtime;

import java.math.BigDecimal;
import java.math.BigInteger;

/**
 * COBOL MOVE rules for alphanumeric receiving items, and between alphanumeric and numeric items.
 * Numeric receiving items are covered by {@link Decimals#fit} and the codecs; numeric-edited ones
 * by {@link NumericEditor}.
 */
public final class Moves {

  private Moves() {}

  /**
   * {@code MOVE text TO item}: left-aligned, padded with spaces, cut on the right; with {@code
   * JUSTIFIED RIGHT}: right-aligned, padded on the left, cut on the left.
   *
   * @param text the sending item's characters
   * @param length the receiving item's length
   * @param justifiedRight whether the receiving item has {@code JUSTIFIED RIGHT}
   */
  public static String alphanumeric(String text, int length, boolean justifiedRight) {
    if (text.length() >= length) {
      return justifiedRight ? text.substring(text.length() - length) : text.substring(0, length);
    }
    String pad = " ".repeat(length - text.length());
    return justifiedRight ? pad + text : text + pad;
  }

  /**
   * {@code MOVE number TO alphanumeric-item}: the sending item's digits as stored (no sign, no
   * decimal point), moved as text.
   *
   * @param value the sending item's value
   * @param source the sending item's digits, scale and sign
   * @param length the receiving item's length
   * @param justifiedRight whether the receiving item has {@code JUSTIFIED RIGHT}
   */
  public static String numericToAlphanumeric(
      BigDecimal value, NumericType source, int length, boolean justifiedRight) {
    String digits = Decimals.digitString(source.fit(value), source.digits());
    return alphanumeric(digits, length, justifiedRight);
  }

  /**
   * {@code MOVE text TO numeric-item}: the text is read as an unsigned integer and then moved like
   * a number (aligned on the decimal point, high-order digits dropped).
   *
   * @param text the sending item's characters
   * @param target the receiving item's digits, scale and sign
   * @throws CobolDataException if the text is not all digits
   */
  public static BigDecimal alphanumericToNumeric(String text, NumericType target) {
    if (text.isEmpty() || !text.chars().allMatch(c -> c >= '0' && c <= '9')) {
      throw new CobolDataException("not digits: \"" + text + "\"");
    }
    return target.fit(new BigDecimal(new BigInteger(text)));
  }

  /**
   * {@code MOVE text TO alphanumeric-edited-item}: characters fill the {@code X}, {@code A} and
   * {@code 9} positions from the left; {@code B}, {@code 0} and {@code /} are inserted.
   *
   * @param text the sending item's characters
   * @param pic the receiving item's PICTURE
   */
  public static String alphanumericEdited(String text, Pic pic) {
    if (pic.category() != Pic.Category.ALPHANUMERIC_EDITED) {
      throw new IllegalArgumentException("not an alphanumeric-edited PICTURE: " + pic.symbols());
    }
    StringBuilder out = new StringBuilder(pic.length());
    int next = 0;
    String symbols = pic.symbols();
    for (int i = 0; i < symbols.length(); i++) {
      char c = symbols.charAt(i);
      switch (c) {
        case 'B' -> out.append(' ');
        case '0', '/' -> out.append(c);
        default -> out.append(next < text.length() ? text.charAt(next++) : ' ');
      }
    }
    return out.toString();
  }
}
