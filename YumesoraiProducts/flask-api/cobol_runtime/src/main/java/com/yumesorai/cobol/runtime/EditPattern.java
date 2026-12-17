package com.yumesorai.cobol.runtime;

/**
 * The role of each position of a numeric-edited PICTURE.
 *
 * <p>A floating insertion string is the leftmost run of two or more {@code $}, {@code +} or {@code
 * -} symbols (insertion symbols may sit between them); its first symbol holds only the currency
 * sign or the sign, the others hold digits. A {@code +} or {@code -} at the right end is a fixed
 * sign when it is the only sign symbol of the PICTURE.
 */
final class EditPattern {

  /** What a position does. */
  enum Role {
    DIGIT,
    SUPPRESS,
    FLOAT_FIRST,
    FLOAT_DIGIT,
    POINT,
    IMPLIED_POINT,
    INSERT,
    FIXED_PLUS,
    FIXED_MINUS,
    CREDIT,
    DEBIT,
    CURRENCY
  }

  private final Role[] roles;
  private final String symbols;
  private final char floatChar;
  private final int firstFloat;
  private final int lastFloat;
  private final boolean asterisk;

  private EditPattern(
      String symbols,
      Role[] roles,
      char floatChar,
      int firstFloat,
      int lastFloat,
      boolean asterisk) {
    this.symbols = symbols;
    this.roles = roles;
    this.floatChar = floatChar;
    this.firstFloat = firstFloat;
    this.lastFloat = lastFloat;
    this.asterisk = asterisk;
  }

  static EditPattern of(String symbols, boolean decimalPointIsComma) {
    if (symbols.indexOf('P') >= 0 || symbols.indexOf('S') >= 0) {
      throw new IllegalArgumentException("P and S are not supported in an edited PICTURE");
    }
    char point = decimalPointIsComma ? ',' : '.';
    int n = symbols.length();
    Role[] roles = new Role[n];
    int end = n;
    if (symbols.endsWith("CR") || symbols.endsWith("DB")) {
      Role r = symbols.endsWith("CR") ? Role.CREDIT : Role.DEBIT;
      roles[n - 2] = r;
      roles[n - 1] = r;
      end = n - 2;
    } else if (n > 1
        && (symbols.charAt(n - 1) == '+' || symbols.charAt(n - 1) == '-')
        && noSignBefore(symbols, n - 1)) {
      // a sign at the right end is fixed only if it is the only sign symbol: otherwise it ends
      // a floating sign string (which may continue past the decimal point, as in +++.+)
      roles[n - 1] = symbols.charAt(n - 1) == '+' ? Role.FIXED_PLUS : Role.FIXED_MINUS;
      end = n - 1;
    }
    char floatChar = findFloatChar(symbols, end);
    int firstFloat = floatChar == 0 ? -1 : symbols.indexOf(floatChar);
    int lastFloat = floatChar == 0 ? -1 : symbols.lastIndexOf(floatChar, end - 1);
    for (int i = 0; i < end; i++) {
      char c = symbols.charAt(i);
      if (i >= firstFloat && i <= lastFloat && c == floatChar) {
        roles[i] = i == firstFloat ? Role.FLOAT_FIRST : Role.FLOAT_DIGIT;
      } else if (c == '9') {
        roles[i] = Role.DIGIT;
      } else if (c == 'Z' || c == '*') {
        roles[i] = Role.SUPPRESS;
      } else if (c == point) {
        roles[i] = Role.POINT;
      } else if (c == 'V') {
        roles[i] = Role.IMPLIED_POINT;
      } else if (c == ',' || c == '.' || c == 'B' || c == '0' || c == '/') {
        roles[i] = Role.INSERT;
      } else if (c == '+') {
        roles[i] = Role.FIXED_PLUS;
      } else if (c == '-') {
        roles[i] = Role.FIXED_MINUS;
      } else if (c == '$') {
        roles[i] = Role.CURRENCY;
      } else {
        throw new IllegalArgumentException("symbol " + c + " in edited PICTURE " + symbols);
      }
    }
    boolean asterisk = symbols.indexOf('*') >= 0;
    return new EditPattern(symbols, roles, floatChar, firstFloat, lastFloat, asterisk);
  }

  private static boolean noSignBefore(String symbols, int end) {
    for (int i = 0; i < end; i++) {
      if (symbols.charAt(i) == '+' || symbols.charAt(i) == '-') {
        return false;
      }
    }
    return true;
  }

  private static char findFloatChar(String symbols, int end) {
    for (char c : new char[] {'$', '+', '-'}) {
      int count = 0;
      for (int i = 0; i < end; i++) {
        count += symbols.charAt(i) == c ? 1 : 0;
      }
      if (count >= 2) {
        return c;
      }
    }
    return 0;
  }

  int size() {
    return roles.length;
  }

  Role role(int i) {
    return roles[i];
  }

  char symbol(int i) {
    return symbols.charAt(i);
  }

  char floatChar() {
    return floatChar;
  }

  boolean asterisk() {
    return asterisk;
  }

  /** Whether position {@code i} lies inside the floating insertion string. */
  boolean inFloat(int i) {
    return firstFloat >= 0 && i > firstFloat && i < lastFloat;
  }

  boolean isDigitPosition(int i) {
    Role r = roles[i];
    return r == Role.DIGIT || r == Role.SUPPRESS || r == Role.FLOAT_DIGIT;
  }

  int digitCount() {
    int count = 0;
    for (int i = 0; i < roles.length; i++) {
      count += isDigitPosition(i) ? 1 : 0;
    }
    return count;
  }

  /** Whether every digit position can be suppressed (no {@code 9}). */
  boolean allSuppressible() {
    for (Role r : roles) {
      if (r == Role.DIGIT) {
        return false;
      }
    }
    return true;
  }
}
