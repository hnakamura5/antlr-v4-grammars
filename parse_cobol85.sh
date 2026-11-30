#!/usr/bin/env bash
# Cobol85Main.java をコンパイルし、ビルド済みの COBOL85 JAR で解析する。
# 必要環境: Bash、JDK 11 以上。事前に ./build_cobol85.sh を実行する。
# 相対パスの入力・COPY ファイルは、呼び出し元のディレクトリを基準にする。
# ANTLR runtime を標準の ~/.m2 以外に置いた場合や、ANTLR のバージョンを
# 上書きしてビルドした場合は、ANTLR_RUNTIME_JAR に対応する JAR を指定する。

set -euo pipefail

usage() {
    cat <<'EOF'
使用方法: parse_cobol85.sh <COBOLファイル> [RAW|FIXED|VARIABLE|TANDEM] [COPYファイル ...]

例:
  ./parse_cobol85.sh cobol85/examples/example1.txt
  ./parse_cobol85.sh program.cbl FIXED book1.cpy book2.cpy

RAW (既定) は前処理済み入力用。その他の形式ではプリプロセッサを使う。
入力は UTF-8。成功時は標準出力に構文木を出力する。
終了コード: 0=成功、1=解析失敗、2=引数・環境・入出力エラー
環境変数: JAVA_HOME、ANTLR_RUNTIME_JAR (ビルド時と同じバージョンを指定)
EOF
}

if [[ $# == 1 && ( $1 == --help || $1 == -h ) ]]; then
    usage
    exit 0
fi
if [[ $# == 0 ]]; then
    usage >&2
    exit 2
fi

repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
grammar_jar="$repo_dir/cobol85/target/cobol85-1.0-SNAPSHOT.jar"
classes_dir="$repo_dir/target/cobol85-main"
antlr_version="$(sed -n 's:.*<antlr.version>\([^<]*\)</antlr.version>.*:\1:p' "$repo_dir/pom.xml")"
runtime_jar="${ANTLR_RUNTIME_JAR:-$HOME/.m2/repository/org/antlr/antlr4-runtime/$antlr_version/antlr4-runtime-$antlr_version.jar}"

fail() {
    printf 'エラー: %s\n' "$1" >&2
    exit 2
}

if [[ -n ${JAVA_HOME:-} ]]; then
    [[ -x "$JAVA_HOME/bin/java" && -x "$JAVA_HOME/bin/javac" ]] ||
        fail "JAVA_HOME に JDK 11 以上を指定してください: $JAVA_HOME"
    export PATH="$JAVA_HOME/bin:$PATH"
fi
for tool in java javac; do
    command -v "$tool" >/dev/null 2>&1 || fail "$tool がありません。JDK 11 以上が必要です。"
done

[[ -r "$grammar_jar" ]] || fail "COBOL85 JAR がありません。先に $repo_dir/build_cobol85.sh を実行してください。"
[[ -r "$runtime_jar" ]] || fail "ANTLR runtime がありません: $runtime_jar (必要なら ANTLR_RUNTIME_JAR を指定してください)"

classpath="$grammar_jar:$runtime_jar"
# 毎回コンパイルし、Java ソースや依存 JAR の変更を反映する。
mkdir -p -- "$classes_dir" || fail "出力先を作成できません: $classes_dir"
javac --release 11 -encoding UTF-8 -cp "$classpath" -d "$classes_dir" \
    "$repo_dir/Cobol85Main.java" || fail 'Cobol85Main.java のコンパイルに失敗しました。'

# 作業ディレクトリを変えず、Java の終了コードをそのまま返す。
exec java -cp "$classes_dir:$classpath" Cobol85Main "$@"
