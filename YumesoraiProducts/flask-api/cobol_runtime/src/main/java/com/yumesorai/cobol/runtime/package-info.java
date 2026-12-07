/**
 * COBOL data semantics for Java code translated from COBOL.
 *
 * <p>Codecs for the storage formats of IBM mainframe data ({@link
 * com.yumesorai.cobol.runtime.ZonedDecimal}, {@link com.yumesorai.cobol.runtime.PackedDecimal},
 * {@link com.yumesorai.cobol.runtime.BinaryInteger}, {@link
 * com.yumesorai.cobol.runtime.FloatingPoint}, {@link com.yumesorai.cobol.runtime.CodePage}), the
 * MOVE rules ({@link com.yumesorai.cobol.runtime.Decimals}, {@link
 * com.yumesorai.cobol.runtime.Moves}), PICTURE editing ({@link
 * com.yumesorai.cobol.runtime.NumericEditor}) and arithmetic statements with IBM's intermediate
 * precision, {@code ROUNDED} modes and {@code ON SIZE ERROR} ({@link
 * com.yumesorai.cobol.runtime.Arithmetic}, {@link com.yumesorai.cobol.runtime.Expr}, {@link
 * com.yumesorai.cobol.runtime.Receiver}). The rules are IBM Enterprise COBOL's; each is checked
 * against GnuCOBOL by the platform's harness.
 */
package com.yumesorai.cobol.runtime;
