package com.yumesorai.cobol;

import io.proleap.cobol.CobolParser;
import io.proleap.cobol.asg.metamodel.CompilationUnit;
import io.proleap.cobol.asg.metamodel.Program;
import io.proleap.cobol.asg.params.CobolParserParams;
import io.proleap.cobol.asg.params.impl.CobolParserParamsImpl;
import io.proleap.cobol.asg.runner.impl.CobolParserRunnerImpl;
import io.proleap.cobol.preprocessor.CobolPreprocessor.CobolSourceFormatEnum;
import io.proleap.cobol.preprocessor.impl.CobolPreprocessorImpl;
import java.io.File;
import java.io.PrintStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Deque;
import java.util.List;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import org.antlr.v4.runtime.ParserRuleContext;
import org.antlr.v4.runtime.misc.Interval;
import org.antlr.v4.runtime.tree.ParseTree;

/**
 * Parses COBOL programs with ProLeap and prints one JSON object per program (one per line).
 *
 * <p>Input: a manifest file, one program per line: {@code <program file> TAB <copybook dirs separated
 * by ;>}. Programs are expected after the Yumesorai pre-step (fixed format, EXEC blocks lifted,
 * {@code *YSRC} sentinel comments around COPY statements), so every position can be mapped back to
 * its original file and line.
 */
public final class Export {
  private static final int TIMEOUT_SECONDS = 120;
  private static final int MAX_TEXT = 4000;

  private Export() {}

  /** Entry point. */
  public static void main(String[] args) throws Exception {
    PrintStream out = new PrintStream(System.out, true, StandardCharsets.UTF_8);
    ExecutorService pool = Executors.newSingleThreadExecutor(Export::daemon);
    for (String line : Files.readAllLines(Path.of(args[0]), StandardCharsets.UTF_8)) {
      if (line.isBlank()) {
        continue;
      }
      String[] parts = line.split("\t", -1);
      File file = new File(parts[0]);
      List<File> dirs = new ArrayList<>();
      for (String d : parts.length > 1 ? parts[1].split(";") : new String[0]) {
        if (!d.isBlank()) {
          dirs.add(new File(d));
        }
      }
      long t0 = System.nanoTime();
      Future<String> result = pool.submit(() -> exportProgram(file, dirs));
      String json;
      try {
        json = result.get(TIMEOUT_SECONDS, TimeUnit.SECONDS);
      } catch (java.util.concurrent.TimeoutException e) {
        result.cancel(true);
        pool = Executors.newSingleThreadExecutor(Export::daemon);
        json = failure(file, "parse timed out after " + TIMEOUT_SECONDS + " s", t0);
      } catch (java.util.concurrent.ExecutionException e) {
        Throwable cause = e.getCause() != null ? e.getCause() : e;
        json = failure(file, String.valueOf(cause.getMessage()), t0);
      }
      out.println(json);
    }
    System.exit(0);
  }

  private static Thread daemon(Runnable r) {
    Thread t = new Thread(r);
    t.setDaemon(true);
    return t;
  }

  private static CobolParserParams params(List<File> dirs) {
    CobolParserParams params = new CobolParserParamsImpl();
    params.setFormat(CobolSourceFormatEnum.FIXED);
    params.setCopyBookDirectories(dirs);
    params.setCopyBookExtensions(Arrays.asList("", "cpy", "CPY", "cbl", "CBL", "cob", "txt"));
    params.setIgnoreSyntaxErrors(false);
    return params;
  }

  private static String failure(File file, String error, long t0) {
    Json j = new Json();
    j.open().key("file").str(file.getName()).key("ok").raw("false");
    j.key("error").str(error.length() > 600 ? error.substring(0, 600) : error);
    j.key("ms").raw(String.valueOf((System.nanoTime() - t0) / 1_000_000)).close();
    return j.toString();
  }

  static String exportProgram(File file, List<File> dirs) throws Exception {
    long t0 = System.nanoTime();
    CobolParserParams params = params(dirs);
    String preprocessed = new CobolPreprocessorImpl().process(file, params);
    LineMap map = new LineMap(preprocessed, file.getName());
    Program program;
    try {
      program = new CobolParserRunnerImpl().analyzeFile(file, params);
    } catch (RuntimeException e) {
      // ProLeap reports lines of the expanded text: map them to the original file and line
      String msg = String.valueOf(e.getMessage());
      java.util.regex.Matcher m = java.util.regex.Pattern.compile("line (\\d+):(\\d+)").matcher(msg);
      Json j = new Json();
      j.open().key("file").str(file.getName()).key("ok").raw("false");
      j.key("error").str(msg.length() > 600 ? msg.substring(0, 600) : msg);
      if (m.find()) {
        int at = Integer.parseInt(m.group(1));
        j.key("error_source").str(map.file(at)).key("error_line").raw(String.valueOf(map.line(at)));
      }
      j.key("ms").raw(String.valueOf((System.nanoTime() - t0) / 1_000_000)).close();
      return j.toString();
    }
    Json j = new Json();
    j.open().key("file").str(file.getName()).key("ok").raw("true").key("error").raw("null");
    for (CompilationUnit cu : program.getCompilationUnits()) {
      Walker w = new Walker(j, map);
      w.compilationUnit(cu.getCtx());
    }
    j.key("ms").raw(String.valueOf((System.nanoTime() - t0) / 1_000_000)).close();
    return j.toString();
  }

  /** Maps lines of the preprocessed text back to (file, line) using the *YSRC sentinels. */
  static final class LineMap {
    private final List<String> files = new ArrayList<>();
    private final List<Integer> lines = new ArrayList<>();

    LineMap(String preprocessed, String mainFile) {
      Deque<String[]> stack = new ArrayDeque<>();
      String currentFile = mainFile;
      int next = 1;
      files.add(currentFile); // index 0 unused (lines are 1-based)
      lines.add(0);
      for (String raw : preprocessed.split("\n", -1)) {
        String text = raw.trim();
        int at = text.indexOf("YSRC ");
        if (at >= 0 && text.startsWith("*")) {
          String[] f = text.substring(at + 5).trim().split("\\s+");
          if (f.length >= 4 && "COPY".equals(f[0])) {
            // YSRC COPY <name> AT <line>: the copybook's lines follow
            stack.push(new String[] {currentFile, f[3]});
            currentFile = f[1];
            next = 1;
          } else if (f.length >= 2 && "LINE".equals(f[0])) {
            // YSRC LINE <n>: the next line is line n of the current file (after a split line)
            next = Integer.parseInt(f[1]);
          } else if (f.length >= 2 && "RESUME".equals(f[0])) {
            // YSRC RESUME <line>: back in the including file after the COPY statement
            String[] outer = stack.isEmpty() ? new String[] {mainFile, f[1]} : stack.pop();
            currentFile = outer[0];
            next = Integer.parseInt(f[1]);
          }
          files.add(currentFile);
          lines.add(0);
          continue;
        }
        files.add(currentFile);
        lines.add(next++);
      }
    }

    String file(int preprocessedLine) {
      return preprocessedLine < files.size() ? files.get(preprocessedLine) : files.get(files.size() - 1);
    }

    int line(int preprocessedLine) {
      return preprocessedLine < lines.size() ? lines.get(preprocessedLine) : 0;
    }
  }

  /** Walks the parse tree and writes the export JSON. */
  static final class Walker {
    private final Json j;
    private final LineMap map;

    Walker(Json j, LineMap map) {
      this.j = j;
      this.map = map;
    }

    void compilationUnit(ParserRuleContext unit) {
      ParserRuleContext programId = find(unit, CobolParser.ProgramIdParagraphContext.class);
      String id = null;
      if (programId instanceof CobolParser.ProgramIdParagraphContext p && p.programName() != null) {
        id = p.programName().getText();
      }
      j.key("program_id").str(id);
      j.key("files").arr();
      for (ParserRuleContext fc : findAll(unit, CobolParser.FileControlEntryContext.class)) {
        CobolParser.FileControlEntryContext e = (CobolParser.FileControlEntryContext) fc;
        j.open().key("name").str(e.selectClause() != null ? e.selectClause().fileName().getText() : null);
        pos(fc);
        j.key("text").str(text(fc)).close();
      }
      j.end();
      j.key("data").arr();
      for (ParserRuleContext section : findAll(unit, ParserRuleContext.class)) {
        String name = sectionName(section);
        if (name == null) {
          continue;
        }
        if (section instanceof CobolParser.FileSectionContext fs) {
          for (CobolParser.FileDescriptionEntryContext fd : fs.fileDescriptionEntry()) {
            String fdName = fd.fileName().getText();
            for (CobolParser.DataDescriptionEntryContext e : fd.dataDescriptionEntry()) {
              dataEntry(e, name, fdName);
            }
          }
        } else {
          for (ParserRuleContext e : childrenOf(section, CobolParser.DataDescriptionEntryContext.class)) {
            dataEntry((CobolParser.DataDescriptionEntryContext) e, name, null);
          }
        }
      }
      j.end();
      ParserRuleContext proc = find(unit, CobolParser.ProcedureDivisionContext.class);
      j.key("procedure");
      if (proc == null) {
        j.raw("null");
        return;
      }
      CobolParser.ProcedureDivisionContext pd = (CobolParser.ProcedureDivisionContext) proc;
      j.open();
      pos(pd);
      j.key("using").str(pd.procedureDivisionUsingClause() != null ? text(pd.procedureDivisionUsingClause()) : null);
      CobolParser.ProcedureDivisionBodyContext body = pd.procedureDivisionBody();
      j.key("paragraphs").arr();
      if (body != null && body.paragraphs() != null) {
        paragraphs(body.paragraphs(), null);
      }
      j.end();
      j.key("sections").arr();
      if (body != null) {
        for (CobolParser.ProcedureSectionContext s : body.procedureSection()) {
          j.open().key("name").str(s.procedureSectionHeader().sectionName().getText());
          pos(s);
          j.key("paragraphs").arr();
          paragraphs(s.paragraphs(), s.procedureSectionHeader().sectionName().getText());
          j.end().close();
        }
      }
      j.end().close();
    }

    private void paragraphs(CobolParser.ParagraphsContext ps, String section) {
      if (ps == null) {
        return;
      }
      if (!ps.sentence().isEmpty()) {
        // Statements before the first paragraph name
        j.open().key("name").raw("null");
        pos(ps.sentence().get(0));
        j.key("statements").arr();
        for (CobolParser.SentenceContext s : ps.sentence()) {
          for (CobolParser.StatementContext st : s.statement()) {
            statement(st);
          }
        }
        j.end().close();
      }
      for (CobolParser.ParagraphContext p : ps.paragraph()) {
        j.open().key("name").str(p.paragraphName().getText());
        pos(p);
        j.key("statements").arr();
        for (CobolParser.SentenceContext s : p.sentence()) {
          for (CobolParser.StatementContext st : s.statement()) {
            statement(st);
          }
        }
        j.end().close();
      }
    }

    private void statement(CobolParser.StatementContext st) {
      ParseTree kind = st.getChild(0);
      String type = kind.getClass().getSimpleName().replace("StatementContext", "").replace("Context", "");
      j.open().key("type").str(type);
      pos(st);
      j.key("text").str(text(st));
      List<CobolParser.StatementContext> nested = new ArrayList<>();
      for (int i = 0; i < st.getChildCount(); i++) {
        nestedStatements(st.getChild(i), nested);
      }
      if (!nested.isEmpty()) {
        j.key("children").arr();
        for (CobolParser.StatementContext n : nested) {
          statement(n);
        }
        j.end();
      }
      j.close();
    }

    private void nestedStatements(ParseTree node, List<CobolParser.StatementContext> out) {
      if (node instanceof CobolParser.StatementContext s) {
        out.add(s);
        return;
      }
      for (int i = 0; i < node.getChildCount(); i++) {
        nestedStatements(node.getChild(i), out);
      }
    }

    private void dataEntry(CobolParser.DataDescriptionEntryContext e, String section, String fd) {
      ParserRuleContext f = (ParserRuleContext) e.getChild(0);
      j.open().key("section").str(section).key("fd").str(fd);
      pos(f);
      if (f instanceof CobolParser.DataDescriptionEntryFormat1Context d) {
        j.key("level").str(d.getChild(0).getText());
        j.key("name").str(d.dataName() != null ? d.dataName().getText() : "FILLER");
        for (int i = 1; i < d.getChildCount(); i++) {
          if (d.getChild(i) instanceof ParserRuleContext c) {
            String k = clauseKey(c);
            if (k != null) {
              j.key(k).str(text(c));
            }
          }
        }
      } else if (f instanceof CobolParser.DataDescriptionEntryFormat2Context d) {
        j.key("level").str("66").key("name").str(d.dataName().getText());
        j.key("renames").str(text(d.dataRenamesClause()));
      } else if (f instanceof CobolParser.DataDescriptionEntryFormat3Context d) {
        j.key("level").str("88").key("name").str(d.conditionName().getText());
        j.key("value").str(text(d.dataValueClause()));
      } else {
        j.key("level").str(null).key("name").str(null).key("other").str(text(f));
      }
      j.close();
    }

    private static String clauseKey(ParserRuleContext c) {
      if (c instanceof CobolParser.DataPictureClauseContext) {
        return "pic";
      } else if (c instanceof CobolParser.DataUsageClauseContext) {
        return "usage";
      } else if (c instanceof CobolParser.DataOccursClauseContext) {
        return "occurs";
      } else if (c instanceof CobolParser.DataRedefinesClauseContext) {
        return "redefines";
      } else if (c instanceof CobolParser.DataValueClauseContext) {
        return "value";
      } else if (c instanceof CobolParser.DataSignClauseContext) {
        return "sign";
      } else if (c instanceof CobolParser.DataSynchronizedClauseContext) {
        return "sync";
      } else if (c instanceof CobolParser.DataJustifiedClauseContext) {
        return "justified";
      } else if (c instanceof CobolParser.DataBlankWhenZeroClauseContext) {
        return "blank_when_zero";
      } else if (c instanceof CobolParser.DataExternalClauseContext) {
        return "external";
      } else if (c instanceof CobolParser.DataGlobalClauseContext) {
        return "global";
      }
      return null;
    }

    private static String sectionName(ParserRuleContext c) {
      if (c instanceof CobolParser.FileSectionContext) {
        return "FILE";
      } else if (c instanceof CobolParser.WorkingStorageSectionContext) {
        return "WORKING-STORAGE";
      } else if (c instanceof CobolParser.LocalStorageSectionContext) {
        return "LOCAL-STORAGE";
      } else if (c instanceof CobolParser.LinkageSectionContext) {
        return "LINKAGE";
      }
      return null;
    }

    private void pos(ParserRuleContext c) {
      int start = c.getStart().getLine();
      int stop = c.getStop() != null ? c.getStop().getLine() : start;
      j.key("source").str(map.file(start)).key("line").raw(String.valueOf(map.line(start)));
      j.key("end_line").raw(String.valueOf(map.line(stop)));
    }

    private static String text(ParserRuleContext c) {
      if (c == null || c.getStart() == null) {
        return null;
      }
      int a = c.getStart().getStartIndex();
      int b = c.getStop() != null ? c.getStop().getStopIndex() : a;
      String t = b >= a ? c.getStart().getInputStream().getText(Interval.of(a, b)) : c.getText();
      t = t.replaceAll("(?m)^\\s*\\*>.*$\\n?", "").replaceAll("\\s+", " ").trim();
      return t.length() > MAX_TEXT ? t.substring(0, MAX_TEXT) : t;
    }

    private static ParserRuleContext find(ParseTree node, Class<?> type) {
      if (type.isInstance(node)) {
        return (ParserRuleContext) node;
      }
      for (int i = 0; i < node.getChildCount(); i++) {
        ParserRuleContext r = find(node.getChild(i), type);
        if (r != null) {
          return r;
        }
      }
      return null;
    }

    private static List<ParserRuleContext> findAll(ParseTree node, Class<?> type) {
      List<ParserRuleContext> out = new ArrayList<>();
      collect(node, type, out);
      return out;
    }

    private static void collect(ParseTree node, Class<?> type, List<ParserRuleContext> out) {
      if (type.isInstance(node)) {
        out.add((ParserRuleContext) node);
      }
      for (int i = 0; i < node.getChildCount(); i++) {
        collect(node.getChild(i), type, out);
      }
    }

    private static List<ParserRuleContext> childrenOf(ParserRuleContext node, Class<?> type) {
      List<ParserRuleContext> out = new ArrayList<>();
      for (int i = 0; i < node.getChildCount(); i++) {
        if (type.isInstance(node.getChild(i))) {
          out.add((ParserRuleContext) node.getChild(i));
        }
      }
      return out;
    }
  }

  /** Minimal JSON writer (no dependencies). */
  static final class Json {
    private final StringBuilder sb = new StringBuilder();
    private boolean first = true;

    Json open() {
      sep();
      sb.append('{');
      first = true;
      return this;
    }

    Json close() {
      sb.append('}');
      first = false;
      return this;
    }

    Json arr() {
      sb.append('[');
      first = true;
      return this;
    }

    Json end() {
      sb.append(']');
      first = false;
      return this;
    }

    Json key(String k) {
      sep();
      sb.append('"').append(k).append("\":");
      first = true;
      return this;
    }

    Json str(String s) {
      if (s == null) {
        return raw("null");
      }
      sep();
      sb.append('"');
      for (char c : s.toCharArray()) {
        switch (c) {
          case '"' -> sb.append("\\\"");
          case '\\' -> sb.append("\\\\");
          case '\n' -> sb.append("\\n");
          case '\r' -> sb.append("\\r");
          case '\t' -> sb.append("\\t");
          default -> {
            if (c < 0x20) {
              sb.append(String.format("\\u%04x", (int) c));
            } else {
              sb.append(c);
            }
          }
        }
      }
      sb.append('"');
      first = false;
      return this;
    }

    Json raw(String s) {
      sep();
      sb.append(s);
      first = false;
      return this;
    }

    private void sep() {
      if (!first) {
        sb.append(',');
      }
      first = true;
    }

    @Override
    public String toString() {
      return sb.toString();
    }
  }
}
