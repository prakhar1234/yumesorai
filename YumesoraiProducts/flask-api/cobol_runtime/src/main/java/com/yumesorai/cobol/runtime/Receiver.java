package com.yumesorai.cobol.runtime;

import java.math.BigDecimal;
import java.math.BigInteger;
import java.math.RoundingMode;
import java.util.Objects;

/**
 * An item that receives the result of an arithmetic statement, with its {@code ROUNDED} phrase.
 *
 * @param type digits, scale and sign of the item's PICTURE
 * @param storage how the item limits the values it can hold
 * @param bytes size of a binary item (2, 4 or 8); 0 for a decimal item
 * @param rounding the {@code ROUNDED} phrase written for this item
 */
public record Receiver(NumericType type, Storage storage, int bytes, Rounding rounding) {

  /** What limits the values an item can hold. */
  public enum Storage {
    /** Display, packed or numeric-edited: the PICTURE digits. */
    DECIMAL,
    /** Binary cut to its PICTURE digits: {@code COMP} with IBM {@code TRUNC(STD)}. */
    BINARY_PICTURE,
    /**
     * Binary limited only by its bytes: {@code COMP-5}, or {@code COMP} with {@code TRUNC(BIN)}.
     */
    BINARY_FULL
  }

  /** Checks the parts. */
  public Receiver {
    Objects.requireNonNull(type, "type");
    Objects.requireNonNull(storage, "storage");
    Objects.requireNonNull(rounding, "rounding");
    if (storage != Storage.DECIMAL && bytes != 2 && bytes != 4 && bytes != 8) {
      throw new IllegalArgumentException("a binary item has 2, 4 or 8 bytes, not " + bytes);
    }
  }

  /** A display, packed or numeric-edited item without {@code ROUNDED}. */
  public static Receiver decimal(NumericType type) {
    return new Receiver(type, Storage.DECIMAL, 0, Rounding.TRUNCATION);
  }

  /**
   * A binary item without {@code ROUNDED}, with IBM's sizes (2, 4 or 8 bytes by PICTURE digits).
   *
   * @param type the item's digits, scale and sign
   * @param trunc {@link BinaryInteger.Trunc#STD} cuts to the PICTURE, {@code BIN} to the bytes
   */
  public static Receiver binary(NumericType type, BinaryInteger.Trunc trunc) {
    Storage storage =
        trunc == BinaryInteger.Trunc.STD ? Storage.BINARY_PICTURE : Storage.BINARY_FULL;
    return new Receiver(type, storage, BinaryInteger.size(type), Rounding.TRUNCATION);
  }

  /** The same item with a {@code ROUNDED} phrase. */
  public Receiver rounded(Rounding mode) {
    return new Receiver(type, storage, bytes, mode);
  }

  /** Decimal places this receiver needs from the intermediate result. */
  int decimalsNeeded() {
    return Math.max(type.scale(), 0) + (rounding.rounded() ? 1 : 0);
  }

  /**
   * Fits a result to this item.
   *
   * @param result the result of the expression
   * @return the value to store and whether it is a size error
   */
  Stored store(BigDecimal result) {
    BigDecimal scaled;
    if (rounding == Rounding.PROHIBITED) {
      if (result.stripTrailingZeros().scale() > type.scale()) {
        return Stored.sizeError(fitWithoutRounding(result));
      }
      scaled = result.setScale(type.scale(), RoundingMode.UNNECESSARY);
    } else {
      scaled = result.setScale(type.scale(), rounding.mode());
    }
    if (!type.signed()) {
      scaled = scaled.abs();
    }
    BigInteger unscaled = scaled.unscaledValue();
    if (fits(unscaled)) {
      return Stored.value(scaled);
    }
    return Stored.sizeError(new BigDecimal(cut(unscaled), type.scale()));
  }

  private BigDecimal fitWithoutRounding(BigDecimal result) {
    BigDecimal scaled = result.setScale(type.scale(), RoundingMode.DOWN);
    if (!type.signed()) {
      scaled = scaled.abs();
    }
    return new BigDecimal(cut(scaled.unscaledValue()), type.scale());
  }

  private boolean fits(BigInteger unscaled) {
    if (storage != Storage.BINARY_FULL) {
      return unscaled.abs().compareTo(BigInteger.TEN.pow(type.digits())) < 0;
    }
    int bits = bytes * 8;
    if (type.signed()) {
      return unscaled.bitLength() < bits;
    }
    return unscaled.signum() >= 0 && unscaled.bitLength() <= bits;
  }

  /** The high-order digits or bits the item cannot hold are dropped. */
  private BigInteger cut(BigInteger unscaled) {
    if (storage != Storage.BINARY_FULL) {
      BigInteger kept = unscaled.abs().mod(BigInteger.TEN.pow(type.digits()));
      return unscaled.signum() < 0 ? kept.negate() : kept;
    }
    int bits = bytes * 8;
    BigInteger wrapped = unscaled.mod(BigInteger.ONE.shiftLeft(bits));
    if (type.signed() && wrapped.testBit(bits - 1)) {
      wrapped = wrapped.subtract(BigInteger.ONE.shiftLeft(bits));
    }
    return wrapped;
  }
}
