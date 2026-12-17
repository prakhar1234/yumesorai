package com.yumesorai.cobol.runtime;

import java.nio.ByteBuffer;
import java.nio.CharBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.Charset;
import java.nio.charset.CodingErrorAction;

/** Character encodings of COBOL text data. */
public enum CodePage {
  /** EBCDIC for the US and Canada (IBM-037), the usual code page of mainframe files. */
  EBCDIC_037("IBM037"),
  /** IBM-037 with the euro sign (IBM-1140). */
  EBCDIC_1140("IBM01140"),
  /** Latin-1 (ASCII and the upper half), for files already converted from EBCDIC. */
  LATIN_1("ISO-8859-1");

  private final String charsetName;

  CodePage(String charsetName) {
    this.charsetName = charsetName;
  }

  /** The Java character set. */
  public Charset charset() {
    return Charset.forName(charsetName);
  }

  /** Whether this is an EBCDIC code page. */
  public boolean isEbcdic() {
    return this != LATIN_1;
  }

  /**
   * Encodes text; every character must exist in the code page.
   *
   * @throws CobolDataException if a character has no code in this code page
   */
  public byte[] encode(String text) {
    try {
      ByteBuffer buf =
          charset()
              .newEncoder()
              .onMalformedInput(CodingErrorAction.REPORT)
              .onUnmappableCharacter(CodingErrorAction.REPORT)
              .encode(CharBuffer.wrap(text));
      byte[] out = new byte[buf.remaining()];
      buf.get(out);
      return out;
    } catch (CharacterCodingException e) {
      throw new CobolDataException("text cannot be written in " + this + ": " + e.getMessage());
    }
  }

  /** Decodes {@code length} bytes from {@code offset} (every byte has a character). */
  public String decode(byte[] data, int offset, int length) {
    return new String(data, offset, length, charset());
  }

  /** The code of one character. */
  public byte code(char c) {
    byte[] b = encode(String.valueOf(c));
    if (b.length != 1) {
      throw new CobolDataException("character " + c + " is not one byte in " + this);
    }
    return b[0];
  }
}
