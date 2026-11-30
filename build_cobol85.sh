#!/usr/bin/env bash
# COBOL85 の Java パーサーを生成・コンパイル・検証し、JAR を作成する。
#
# 手段の比較:
#   * antlr4 の直接実行: 生成のみ。コンパイル、runtime、検証は別途必要。
#   * Trash Toolkit: 複数言語の実行ドライバー向け。追加の .NET 環境が必要。
#   * Maven (採用): 既存の cobol85/pom.xml で上記をまとめて実行できる。
#     ANTLR のバージョンは親 pom.xml の antlr.version (現在 4.13.2) に従う。
#     OS の antlr4 コマンドや Python の antlr4-tools は使用しない。
#
# 必要環境: Bash、JDK 11 以上、Maven 3.9 以上。
# 初回は Maven Central への接続が必要。
#   Ubuntu: sudo apt-get install default-jdk
#   Maven: https://maven.apache.org/install.html のバイナリ配布を展開し、
#          bin を PATH に追加する。mvn --version で 3.9 以上を確認する。
#   Ubuntu 24.04 の apt 版 Maven (3.8.x) は親 POM のプラグイン要件を満たさない。
#   .devcontainer の apt 版 Maven を使う場合も更新が必要。
#
# 使用例 (カレントディレクトリは任意):
#   ./build_cobol85.sh
#   ./build_cobol85.sh -o             # 依存取得済みの場合はオフライン
# 引数は Maven に渡す。例: -Dantlr.version=4.13.2
#
# 出力:
#   cobol85/target/generated-sources/antlr4/  両文法の Java ソース
#   cobol85/target/classes/                  コンパイル結果
#   cobol85/target/cobol85-1.0-SNAPSHOT.jar   io.proleap.cobol パッケージ
# JAR はライブラリ用であり、ANTLR runtime は別途必要。
# cobol85/Java/ のプリプロセッサ実装も含む。利用側でソース形式と
# COPY ファイルを指定して呼び出す。検証対象は既存 examples/ のみ。
# 既存テストプラグイン 1.22 は内部で runtime 4.11.1 を使用するため、
# テスト時に 4.13.2 とのバージョン不一致警告が出る。生成・コンパイルと
# 利用側の runtime は親 POM の antlr.version に従う。
# clean は cobol85/target の前回の生成物を削除してからビルドする。

set -euo pipefail

if [[ ${1:-} == --help || ${1:-} == -h ]]; then
    sed -n '2,/^$/s/^# \{0,1\}//p' "${BASH_SOURCE[0]}"
    exit 0
fi

repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# Maven と同じ JDK を選ぶ。JAVA_HOME が指定されていれば優先する。
if [[ -n ${JAVA_HOME:-} ]]; then
    if [[ ! -x "$JAVA_HOME/bin/java" || ! -x "$JAVA_HOME/bin/javac" ]]; then
        printf 'エラー: JAVA_HOME に JDK を指定してください: %s\n' "$JAVA_HOME" >&2
        exit 1
    fi
    export PATH="$JAVA_HOME/bin:$PATH"
fi

for tool in java javac mvn; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        printf 'エラー: %s がありません。JDK 11 以上と Maven 3.9 以上をインストールしてください。\n' "$tool" >&2
        printf '導入手順: このスクリプトの --help を参照してください。\n' >&2
        exit 1
    fi
done

javac_version="$(javac -version 2>&1)"
if [[ ! $javac_version =~ javac\ ([0-9]+) ]] || (( BASH_REMATCH[1] < 11 )); then
    printf 'エラー: JDK 11 以上が必要です: %s\n' "$javac_version" >&2
    exit 1
fi

# 親 POM の build-helper-maven-plugin 3.8.0 は Maven 3.9.0 以上が必要。
maven_version="$(mvn -Dstyle.color=never --version)"
if [[ ! $maven_version =~ Apache\ Maven\ ([0-9]+)\.([0-9]+) ]] ||
    (( BASH_REMATCH[1] < 3 || (BASH_REMATCH[1] == 3 && BASH_REMATCH[2] < 9) )); then
    printf 'エラー: Maven 3.9 以上が必要です。mvn --version と --help を確認してください。\n' >&2
    exit 1
fi

# 子 POM を直接指定し、他の数百の文法はビルドしない。
# package まで進めることで、生成・コンパイル・サンプル検証も実行する。
mvn -B -f "$repo_dir/cobol85/pom.xml" "$@" clean package

printf '\nCOBOL85 のビルドが完了しました。出力先: %s/cobol85/target/\n' "$repo_dir"
