package com.yumesorai.cobol.runtime;

import java.math.RoundingMode;

/** How a result is fitted to its receiver's decimal places ({@code ROUNDED MODE IS …}). */
public enum Rounding {
  /** No {@code ROUNDED} phrase: extra decimals are dropped. */
  TRUNCATION(RoundingMode.DOWN),
  /** {@code ROUNDED} with no mode: half away from zero. */
  NEAREST_AWAY_FROM_ZERO(RoundingMode.HALF_UP),
  /** {@code ROUNDED MODE IS AWAY-FROM-ZERO}. */
  AWAY_FROM_ZERO(RoundingMode.UP),
  /** {@code ROUNDED MODE IS NEAREST-EVEN} (banker's rounding). */
  NEAREST_EVEN(RoundingMode.HALF_EVEN),
  /** {@code ROUNDED MODE IS NEAREST-TOWARD-ZERO}. */
  NEAREST_TOWARD_ZERO(RoundingMode.HALF_DOWN),
  /** {@code ROUNDED MODE IS TOWARD-GREATER}. */
  TOWARD_GREATER(RoundingMode.CEILING),
  /** {@code ROUNDED MODE IS TOWARD-LESSER}. */
  TOWARD_LESSER(RoundingMode.FLOOR),
  /** {@code ROUNDED MODE IS PROHIBITED}: a result that needs rounding is a size error. */
  PROHIBITED(RoundingMode.UNNECESSARY);

  private final RoundingMode mode;

  Rounding(RoundingMode mode) {
    this.mode = mode;
  }

  /** The Java rounding mode; {@link RoundingMode#UNNECESSARY} for {@link #PROHIBITED}. */
  public RoundingMode mode() {
    return mode;
  }

  /** Whether the statement says {@code ROUNDED} (one more decimal place is carried for it). */
  public boolean rounded() {
    return this != TRUNCATION;
  }
}
