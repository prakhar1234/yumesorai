package com.yumesorai.cobol.runtime;

import java.math.BigDecimal;

/**
 * Formats numbers with a numeric-edited PICTURE, as a COBOL MOVE to such an item does.
 *
 * <p>Supported: {@code 9}; zero suppression with {@code Z} and {@code *}; floating {@code $},
 * {@code +} and {@code -}; fixed {@code +}, {@code -}, {@code $}, {@code CR}, {@code DB}; insertion
 * {@code , . B 0 /}; {@code V}; {@code BLANK WHEN ZERO}; {@code DECIMAL-POINT IS COMMA}; another
 * currency sign. Not supported: {@code P} in edited pictures.
 */
public final class NumericEditor {

  /**
   * Options from the program and the item.
   *
   * @param currency the currency sign ({@code CURRENCY SIGN} clause; {@code $} by default)
   * @param decimalPointIsComma whether the program says {@code DECIMAL-POINT IS COMMA}
   * @param blankWhenZero whether the item has {@code BLANK WHEN ZERO}
   */
  public record Options(char currency, boolean decimalPointIsComma, boolean blankWhenZero) {
    /** {@code $}, decimal point {@code .}, no {@code BLANK WHEN ZERO}. */
    public static final Options DEFAULT = new Options('$', false, false);
  }

  private NumericEditor() {}

  /** Formats {@code value} with a PICTURE string and the default options. */
  public static String format(BigDecimal value, String picture) {
    return format(value, Pic.parse(picture), Options.DEFAULT);
  }

  /**
   * Formats {@code value} as COBOL {@code MOVE value TO item} does for a numeric-edited item.
   *
   * <p>A result whose digits are all zero is shown as positive (no {@code -}, {@code CR} or {@code
   * DB}), even when the value moved was negative.
   *
   * @param value the value moved (decimals beyond the picture are dropped, not rounded)
   * @param pic the item's PICTURE, parsed with the same {@code decimalPointIsComma}
   * @param options currency, decimal point and {@code BLANK WHEN ZERO}
   * @return the edited text, {@code pic.length()} characters
   */
  public static String format(BigDecimal value, Pic pic, Options options) {
    if (pic.category() != Pic.Category.NUMERIC_EDITED) {
      throw new IllegalArgumentException("not a numeric-edited PICTURE: " + pic.symbols());
    }
    EditPattern pattern = EditPattern.of(pic.symbols(), options.decimalPointIsComma());
    BigDecimal stored = Decimals.fit(value, pic.digits(), pic.scale(), true);
    // an edited zero is always positive (no '-', CR or DB), as IBM decimal hardware makes a zero
    // result positive; a stored packed or zoned item keeps the sending sign instead
    boolean negative = stored.signum() < 0;
    if (stored.signum() == 0 && options.blankWhenZero()) {
      return " ".repeat(pic.length());
    }
    if (stored.signum() == 0 && pattern.allSuppressible()) {
      return allSuppressed(pattern, options);
    }
    return new Run(pattern, options, negative, Decimals.digitString(stored, pic.digits())).edit();
  }

  private static String allSuppressed(EditPattern pattern, Options options) {
    StringBuilder out = new StringBuilder(pattern.size());
    char point = options.decimalPointIsComma() ? ',' : '.';
    for (int i = 0; i < pattern.size(); i++) {
      EditPattern.Role role = pattern.role(i);
      if (role == EditPattern.Role.IMPLIED_POINT) {
        continue;
      }
      if (pattern.asterisk()) {
        out.append(role == EditPattern.Role.POINT ? point : '*');
      } else {
        out.append(' ');
      }
    }
    return out.toString();
  }

  /** One editing pass, left to right. */
  private static final class Run {
    private final EditPattern pattern;
    private final Options options;
    private final boolean negative;
    private final String digits;
    private final StringBuilder out;
    private final char fill;
    private int next;
    private boolean significant;
    private boolean floatPlaced;
    private int floatSlot = -1;

    Run(EditPattern pattern, Options options, boolean negative, String digits) {
      this.pattern = pattern;
      this.options = options;
      this.negative = negative;
      this.digits = digits;
      this.out = new StringBuilder(pattern.size());
      this.fill = pattern.asterisk() ? '*' : ' ';
    }

    String edit() {
      int i = 0;
      while (i < pattern.size()) {
        i += step(i);
      }
      return out.toString();
    }

    /** Handles position {@code i}; returns how many positions it used. */
    private int step(int i) {
      switch (pattern.role(i)) {
        case DIGIT -> {
          startSignificance();
          out.append(digits.charAt(next++));
        }
        case SUPPRESS, FLOAT_DIGIT -> {
          char d = digits.charAt(next++);
          if (!significant && d == '0') {
            if (pattern.role(i) == EditPattern.Role.FLOAT_DIGIT) {
              floatSlot = out.length();
              out.append(' ');
            } else {
              out.append(fill);
            }
          } else {
            startSignificance();
            out.append(d);
          }
        }
        case FLOAT_FIRST -> {
          floatSlot = out.length();
          out.append(' ');
        }
        case POINT -> {
          startSignificance();
          out.append(options.decimalPointIsComma() ? ',' : '.');
        }
        case IMPLIED_POINT -> startSignificance();
        case INSERT -> {
          if (!significant && pattern.inFloat(i)) {
            floatSlot = out.length(); // the floating sign may land here, next to the first digit
          }
          out.append(significant ? insertion(pattern.symbol(i)) : fill);
        }
        case FIXED_PLUS -> out.append(negative ? '-' : '+');
        case FIXED_MINUS -> out.append(negative ? '-' : ' ');
        case CREDIT -> {
          out.append(negative ? "CR" : "  ");
          return 2;
        }
        case DEBIT -> {
          out.append(negative ? "DB" : "  ");
          return 2;
        }
        case CURRENCY -> out.append(options.currency());
        default -> throw new IllegalStateException("role " + pattern.role(i));
      }
      return 1;
    }

    private void startSignificance() {
      significant = true;
      if (pattern.floatChar() != 0 && !floatPlaced && floatSlot >= 0) {
        out.setCharAt(floatSlot, floatSymbol());
        floatPlaced = true;
      }
    }

    private char floatSymbol() {
      return switch (pattern.floatChar()) {
        case '$' -> options.currency();
        case '+' -> negative ? '-' : '+';
        default -> negative ? '-' : ' ';
      };
    }

    private static char insertion(char symbol) {
      return symbol == 'B' ? ' ' : symbol;
    }
  }
}
