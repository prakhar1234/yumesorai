package com.yumesorai.cobol.runtime;

/**
 * A parsed COBOL PICTURE string.
 *
 * <p>{@code symbols} has one character per symbol, with repeat counts expanded ({@code 9(3)V99}
 * becomes {@code 999V99}); {@code CR} and {@code DB} stay as two characters. {@code digits} and
 * {@code scale} describe the numeric value the item holds (for numeric-edited items: the digit
 * positions and those after the decimal point); {@code length} is the number of characters the item
 * takes when stored as DISPLAY.
 *
 * @param symbols expanded symbols
 * @param category the item's category
 * @param digits number of digit positions (0 for non-numeric items)
 * @param scale digits after the decimal point; negative for {@code P} scaling on the right
 * @param signed whether the picture has {@code S} (numeric) or a sign symbol (numeric-edited)
 * @param length characters in DISPLAY form, without a separate sign
 */
public record Pic(
    String symbols, Category category, int digits, int scale, boolean signed, int length) {

  /** Category of a data item, from its PICTURE. */
  public enum Category {
    /** Letters and spaces only ({@code A}). */
    ALPHABETIC,
    /** Any characters ({@code X}). */
    ALPHANUMERIC,
    /** Characters with insertion symbols ({@code XXBXX}, {@code 99/99/99} with X). */
    ALPHANUMERIC_EDITED,
    /** A number ({@code 9}, {@code S}, {@code V}, {@code P}). */
    NUMERIC,
    /** A number formatted for display ({@code ZZ9.99}, {@code $$,$$9.99CR}). */
    NUMERIC_EDITED,
    /** National (UTF-16) characters ({@code N}). */
    NATIONAL
  }

  /** Parses a PICTURE string, with or without the {@code PIC} keyword. */
  public static Pic parse(String picture) {
    return parse(picture, false);
  }

  /**
   * Parses a PICTURE string.
   *
   * @param picture the PICTURE string, with or without {@code PIC}/{@code PICTURE} and {@code IS}
   * @param decimalPointIsComma whether the program says {@code DECIMAL-POINT IS COMMA}
   */
  public static Pic parse(String picture, boolean decimalPointIsComma) {
    String body =
        upperAscii(picture.trim())
            .replaceFirst("^PIC(TURE)?\\s+", "")
            .replaceFirst("^IS\\s+", "")
            .replace(" ", "");
    String symbols = expand(body);
    if (symbols.isEmpty()) {
      throw new IllegalArgumentException("empty PICTURE: " + picture);
    }
    String plain = symbols.replace("CR", "").replace("DB", "");
    if (plain.chars().allMatch(c -> c == '9' || c == 'S' || c == 'V' || c == 'P')) {
      return numeric(symbols);
    }
    if (plain.chars().allMatch(c -> c == 'A')) {
      return new Pic(symbols, Category.ALPHABETIC, 0, 0, false, symbols.length());
    }
    if (plain.chars().allMatch(c -> c == 'X' || c == 'A' || c == '9')) {
      return new Pic(symbols, Category.ALPHANUMERIC, 0, 0, false, symbols.length());
    }
    if (plain.chars().allMatch(c -> c == 'N')) {
      return new Pic(symbols, Category.NATIONAL, 0, 0, false, symbols.length());
    }
    if (plain.indexOf('X') >= 0 || plain.indexOf('A') >= 0) {
      return new Pic(symbols, Category.ALPHANUMERIC_EDITED, 0, 0, false, symbols.length());
    }
    return numericEdited(symbols, decimalPointIsComma);
  }

  /** Whether the item holds a number (numeric or numeric-edited). */
  public boolean isNumeric() {
    return category == Category.NUMERIC || category == Category.NUMERIC_EDITED;
  }

  /** PICTURE strings are ASCII: only a-z need upper-casing (no locale or Unicode rules). */
  private static String upperAscii(String s) {
    StringBuilder out = new StringBuilder(s.length());
    for (int i = 0; i < s.length(); i++) {
      char c = s.charAt(i);
      out.append(c >= 'a' && c <= 'z' ? (char) (c - 'a' + 'A') : c);
    }
    return out.toString();
  }

  private static String expand(String body) {
    StringBuilder out = new StringBuilder();
    int i = 0;
    while (i < body.length()) {
      char c = body.charAt(i);
      if (c == '(') {
        int close = body.indexOf(')', i);
        if (close < 0 || out.isEmpty()) {
          throw new IllegalArgumentException("cannot read repeat count in PICTURE " + body);
        }
        int count = Integer.parseInt(body.substring(i + 1, close));
        if (count < 1) {
          throw new IllegalArgumentException("repeat count below 1 in PICTURE " + body);
        }
        char last = out.charAt(out.length() - 1);
        out.append(String.valueOf(last).repeat(count - 1));
        i = close + 1;
      } else {
        out.append(c);
        i++;
      }
    }
    return out.toString();
  }

  private static Pic numeric(String symbols) {
    int digits = 0;
    int p = 0;
    for (int i = 0; i < symbols.length(); i++) {
      char c = symbols.charAt(i);
      if (c == '9') {
        digits++;
      } else if (c == 'P') {
        p++;
      }
    }
    int point = symbols.indexOf('V');
    int scale;
    if (point >= 0) {
      scale = (int) symbols.substring(point + 1).chars().filter(c -> c == '9' || c == 'P').count();
    } else if (p > 0 && symbols.endsWith("P")) {
      scale = -p;
    } else if (p > 0) {
      scale = digits + p;
    } else {
      scale = 0;
    }
    boolean signed = symbols.indexOf('S') >= 0;
    return new Pic(symbols, Category.NUMERIC, digits, scale, signed, digits);
  }

  private static Pic numericEdited(String symbols, boolean decimalPointIsComma) {
    char point = decimalPointIsComma ? ',' : '.';
    EditPattern pattern = EditPattern.of(symbols, decimalPointIsComma);
    int pointAt = symbols.indexOf(point);
    if (pointAt < 0) {
      pointAt = symbols.indexOf('V');
    }
    int scale = 0;
    if (pointAt >= 0) {
      for (int i = pointAt + 1; i < symbols.length(); i++) {
        scale += pattern.isDigitPosition(i) ? 1 : 0;
      }
    }
    int length = symbols.length() - (int) symbols.chars().filter(c -> c == 'V').count();
    boolean signed =
        symbols.indexOf('+') >= 0
            || symbols.indexOf('-') >= 0
            || symbols.endsWith("CR")
            || symbols.endsWith("DB");
    return new Pic(symbols, Category.NUMERIC_EDITED, pattern.digitCount(), scale, signed, length);
  }
}
