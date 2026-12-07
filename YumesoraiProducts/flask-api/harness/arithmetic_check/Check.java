import com.yumesorai.cobol.runtime.Arithmetic;
import com.yumesorai.cobol.runtime.Expr;
import com.yumesorai.cobol.runtime.NumericType;
import com.yumesorai.cobol.runtime.Receiver;
import com.yumesorai.cobol.runtime.Rounding;
import com.yumesorai.cobol.runtime.Stored;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

/**
 * Runs the arithmetic harness cases through the runtime library (harness/arithmetic_check.py
 * writes them and compares the output with GnuCOBOL's). One line in, one line out: "id|result".
 *
 * <p>Case: kind, id, handler (Y/N), receiver, expression; REMAINDER cases: kind, id, handler,
 * quotient, remainder, dividend, divisor. A receiver is "digits,scale,signed,storage,bytes,
 * rounding"; an expression is prefix with parentheses: "( + I:5,2,true:12.34 L:0.20 )". Output: "S"
 * for a size error (with a handler), "THROW" when there is no result (without one), else the
 * stored value(s).
 *
 * <p>Run: java -cp cobol-runtime.jar Check.java cases.tsv
 */
public final class Check {

  private Check() {}

  public static void main(String[] args) throws Exception {
    StringBuilder out = new StringBuilder();
    for (String line : Files.readAllLines(Path.of(args[0]), StandardCharsets.UTF_8)) {
      if (line.isEmpty()) {
        continue;
      }
      String[] f = line.split("\t", -1);
      try {
        out.append(f[1]).append('|').append(run(f)).append('\n');
      } catch (RuntimeException e) {
        out.append(f[1]).append("|ERROR ").append(e).append('\n');
      }
    }
    System.out.print(out);
  }

  private static String run(String[] f) {
    boolean handler = "Y".equals(f[2]);
    if ("R".equals(f[0])) {
      List<Stored> qr =
          Arithmetic.COMPAT.divideWithRemainder(
              parse(f[5]), parse(f[6]), receiver(f[3]), receiver(f[4]));
      if (qr.get(0).sizeError() || qr.get(1).sizeError()) {
        return "S";
      }
      return qr.get(0).value().toPlainString() + "|" + qr.get(1).value().toPlainString();
    }
    Stored s = Arithmetic.COMPAT.compute(parse(f[4]), receiver(f[3])).get(0);
    if (handler) {
      return s.sizeError() ? "S" : s.value().toPlainString();
    }
    return s.value() == null ? "THROW" : s.valueWithoutHandler().toPlainString();
  }

  private static Receiver receiver(String spec) {
    String[] p = spec.split(",");
    NumericType t =
        new NumericType(Integer.parseInt(p[0]), Integer.parseInt(p[1]), Boolean.parseBoolean(p[2]));
    return new Receiver(
        t, Receiver.Storage.valueOf(p[3]), Integer.parseInt(p[4]), Rounding.valueOf(p[5]));
  }

  private static Expr parse(String text) {
    String[] tokens = text.trim().split("\\s+");
    int[] at = {0};
    return expr(tokens, at);
  }

  private static Expr expr(String[] t, int[] at) {
    String tok = t[at[0]++];
    if (!"(".equals(tok)) {
      return operand(tok);
    }
    String op = t[at[0]++];
    Expr result;
    if ("neg".equals(op)) {
      result = Expr.negate(expr(t, at));
    } else {
      Expr left = expr(t, at);
      Expr right = expr(t, at);
      result =
          switch (op) {
            case "+" -> Expr.add(left, right);
            case "-" -> Expr.subtract(left, right);
            case "*" -> Expr.multiply(left, right);
            case "/" -> Expr.divide(left, right);
            case "**" -> Expr.power(left, right);
            default -> throw new IllegalArgumentException("operator " + op);
          };
    }
    if (!")".equals(t[at[0]++])) {
      throw new IllegalArgumentException("missing )");
    }
    return result;
  }

  private static Expr operand(String tok) {
    if (tok.startsWith("L:")) {
      return Expr.literal(tok.substring(2));
    }
    String[] p = tok.substring(2).split(":");
    String[] t = p[0].split(",");
    NumericType type =
        new NumericType(Integer.parseInt(t[0]), Integer.parseInt(t[1]), Boolean.parseBoolean(t[2]));
    return Expr.item(new BigDecimal(p[1]), type);
  }
}
