import io.proleap.cobol.Cobol85Lexer;
import io.proleap.cobol.Cobol85Parser;
import io.proleap.cobol.preprocessor.CobolPreprocessor.CobolSourceFormatEnum;
import io.proleap.cobol.preprocessor.impl.CobolPreprocessorImpl;
import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import org.antlr.v4.runtime.BaseErrorListener;
import org.antlr.v4.runtime.CharStreams;
import org.antlr.v4.runtime.CommonTokenStream;
import org.antlr.v4.runtime.RecognitionException;
import org.antlr.v4.runtime.Recognizer;
import org.antlr.v4.runtime.tree.ParseTree;

/**
 * cobol85 JAR を使って UTF-8 の COBOL ファイルを構文解析する CLI。
 *
 * <p>リポジトリ直下でのコンパイル・実行例 (Bash / JDK 11 以上):
 * <pre>
 * ./build_cobol85.sh
 * CP="cobol85/target/cobol85-1.0-SNAPSHOT.jar:$HOME/.m2/repository/org/antlr/antlr4-runtime/4.13.2/antlr4-runtime-4.13.2.jar"
 * mkdir -p target/cobol85-main
 * javac -encoding UTF-8 -cp "$CP" -d target/cobol85-main Cobol85Main.java
 * java -cp "target/cobol85-main:$CP" Cobol85Main cobol85/examples/example1.txt
 * java -cp "target/cobol85-main:$CP" Cobol85Main program.cbl FIXED book1.cpy book2.cpy
 * </pre>
 * ANTLR runtime のバージョンはビルド時の antlr.version とそろえる。
 * RAW (既定) は前処理済み入力用。FIXED / VARIABLE / TANDEM は JAR 内の
 * プリプロセッサを呼び出す。COPY 用の引数はディレクトリではなく個々のファイル。
 * 成功時は標準出力に構文木、失敗時は標準エラーに診断を出す。
 * 前処理した場合、構文エラーの行・列は前処理後の入力に対応する。
 */
public final class Cobol85Main {
    private Cobol85Main() {
    }

    public static void main(String[] args) {
        System.exit(run(args));
    }

    private static int run(String[] args) {
        if (args.length == 1 && ("--help".equals(args[0]) || "-h".equals(args[0]))) {
            usage();
            return 0;
        }
        if (args.length == 0) {
            usage();
            return 2;
        }

        String format = args.length > 1 ? args[1].toUpperCase(Locale.ROOT) : "RAW";
        CobolSourceFormatEnum sourceFormat = null;
        if (!"RAW".equals(format)) {
            try {
                sourceFormat = CobolSourceFormatEnum.valueOf(format);
            } catch (IllegalArgumentException e) {
                System.err.println("不明なソース形式: " + format);
                usage();
                return 2;
            }
        } else if (args.length > 2) {
            System.err.println("COPY ファイルを指定する場合は FIXED / VARIABLE / TANDEM を選んでください。");
            return 2;
        }

        try {
            List<File> copyFiles = new ArrayList<>();
            for (int i = 2; i < args.length; i++) {
                Path copy = Path.of(args[i]);
                if (!Files.isRegularFile(copy) || !Files.isReadable(copy)) {
                    System.err.println("COPY ファイルを読み込めません: " + copy);
                    return 2;
                }
                copyFiles.add(copy.toFile());
            }

            String source = Files.readString(Path.of(args[0]), StandardCharsets.UTF_8);
            if (sourceFormat != null) {
                source = new CobolPreprocessorImpl().process(source, copyFiles, sourceFormat);
            }

            SyntaxErrors errors = new SyntaxErrors();
            Cobol85Lexer lexer = new Cobol85Lexer(CharStreams.fromString(source, args[0]));
            lexer.removeErrorListeners();
            lexer.addErrorListener(errors);
            Cobol85Parser parser = new Cobol85Parser(new CommonTokenStream(lexer));
            parser.removeErrorListeners();
            parser.addErrorListener(errors);

            // startRule は EOF まで解析する。lexer のエラーも含めて成否を判定する。
            ParseTree tree = parser.startRule();
            if (errors.count > 0) {
                System.err.println("構文解析に失敗しました: " + errors.count + " 件のエラー");
                return 1;
            }
            System.out.println(tree.toStringTree(parser));
            return 0;
        } catch (IOException e) {
            System.err.println("ファイルの読み込みに失敗しました: " + e.getMessage());
            return 2;
        } catch (RuntimeException e) {
            System.err.println("前処理または構文解析に失敗しました: " + e.getMessage());
            return 1;
        }
    }

    private static void usage() {
        System.err.println("使用方法: Cobol85Main <COBOLファイル> [RAW|FIXED|VARIABLE|TANDEM] [COPYファイル ...]");
        System.err.println("終了コード: 0=成功、1=解析失敗、2=引数または入出力エラー");
    }

    private static final class SyntaxErrors extends BaseErrorListener {
        private int count;

        @Override
        public void syntaxError(Recognizer<?, ?> recognizer, Object offendingSymbol,
                int line, int charPositionInLine, String msg, RecognitionException e) {
            count++;
            System.err.printf("%d:%d: %s%n", line, charPositionInLine + 1, msg);
        }
    }
}
