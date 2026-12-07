import com.yumesorai.cobol.runtime.BinaryInteger;
import com.yumesorai.cobol.runtime.CodePage;
import com.yumesorai.cobol.runtime.Moves;
import com.yumesorai.cobol.runtime.NumericEditor;
import com.yumesorai.cobol.runtime.NumericType;
import com.yumesorai.cobol.runtime.PackedDecimal;
import com.yumesorai.cobol.runtime.Pic;
import com.yumesorai.cobol.runtime.ZonedDecimal;
import java.math.BigDecimal;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.HexFormat;

/**
 * Runs the harness cases through the runtime library (harness/runtime_check.py writes the cases
 * and compares the output with GnuCOBOL's). One line in, one line out: "id|result...".
 *
 * <p>Run: java -cp cobol-runtime.jar Check.java cases.tsv
 */
public final class Check {

  private static final HexFormat HEX = HexFormat.of().withUpperCase();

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

  private static NumericType type(String digits, String scale, String signed) {
    return new NumericType(
        Integer.parseInt(digits), Integer.parseInt(scale), Boolean.parseBoolean(signed));
  }

  private static String run(String[] f) {
    switch (f[0]) {
      case "Z" -> {
        NumericType t = type(f[2], f[3], f[4]);
        ZonedDecimal.SignPosition pos = ZonedDecimal.SignPosition.valueOf(f[5]);
        ZonedDecimal.Encoding enc = ZonedDecimal.Encoding.valueOf(f[6]);
        BigDecimal v = new BigDecimal(f[7]);
        byte[] b = ZonedDecimal.encode(v, t, pos, enc);
        byte[] e = ZonedDecimal.encode(v, t, pos, ZonedDecimal.Encoding.EBCDIC);
        return HEX.formatHex(b)
            + "|"
            + ZonedDecimal.decode(b, 0, t, pos, enc).toPlainString()
            + "|"
            + CodePage.EBCDIC_037.decode(e, 0, e.length);
      }
      case "P" -> {
        NumericType t = type(f[2], f[3], f[4]);
        byte[] b = PackedDecimal.encode(new BigDecimal(f[5]), t);
        return HEX.formatHex(b) + "|" + PackedDecimal.decode(b, 0, t).toPlainString();
      }
      case "B" -> {
        NumericType t = type(f[2], f[3], f[4]);
        int size = Integer.parseInt(f[5]);
        ByteOrder order = "LITTLE".equals(f[6]) ? ByteOrder.LITTLE_ENDIAN : ByteOrder.BIG_ENDIAN;
        BinaryInteger.Trunc trunc = BinaryInteger.Trunc.valueOf(f[7]);
        byte[] b = BinaryInteger.encode(new BigDecimal(f[8]), t, size, order, trunc);
        return HEX.formatHex(b) + "|" + BinaryInteger.decode(b, 0, t, size, order).toPlainString();
      }
      case "E" -> {
        return NumericEditor.format(new BigDecimal(f[3]), f[2]);
      }
      case "MA" -> {
        return Moves.alphanumeric(f[4], Integer.parseInt(f[2]), Boolean.parseBoolean(f[3]));
      }
      case "MN" -> {
        NumericType src = new NumericType(Integer.parseInt(f[2]), 0, true);
        return Moves.numericToAlphanumeric(
            new BigDecimal(f[5]), src, Integer.parseInt(f[3]), Boolean.parseBoolean(f[4]));
      }
      case "AN" -> {
        return Moves.alphanumericToNumeric(f[5], type(f[2], f[3], f[4])).toPlainString();
      }
      case "AE" -> {
        return Moves.alphanumericEdited(f[3], Pic.parse(f[2]));
      }
      default -> throw new IllegalArgumentException("kind " + f[0]);
    }
  }
}
