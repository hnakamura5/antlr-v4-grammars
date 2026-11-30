#!/usr/bin/env bash
# GnuCOBOL で COBOL を C に変換し、GCC でコンパイル・リンクする。
# 必要環境: Bash、GnuCOBOL、GCC (Linux / WSL / 開発コンテナ向け)。
# Ubuntu: sudo apt-get install gnucobol gcc
# cobc が GnuCOBOL ランタイムのリンク設定も行う。

set -euo pipefail

usage() {
    cat <<'EOF'
使用方法: compile_cobol.sh [--fixed|--free] [-o 出力ファイル] COBOLファイル

例:
  ./compile_cobol.sh src/example.cbl
  ./compile_cobol.sh -o target/hello src/example.cbl
  ./compile_cobol.sh --free -o target/hello hello.cob

既定は固定形式 (--fixed)。1～6 桁目の行頭番号をそのまま扱える。
自由形式のソースには --free を指定する。
出力の既定値: リポジトリ内の target/cobol/bin/<入力の拡張子を除いた名前>
相対パスは呼び出し元のディレクトリを基準にする。
成功すると実行可能ファイルを生成する。実行は別途行う。
EOF
}

fail() {
    printf 'エラー: %s\n' "$1" >&2
    exit 2
}

format=-fixed
output=
while (( $# > 0 )); do
    case "$1" in
        --help|-h) usage; exit 0 ;;
        --fixed) format=-fixed; shift ;;
        --free) format=-free; shift ;;
        -o)
            (( $# >= 2 )) || fail '-o に出力ファイルを指定してください。'
            [[ -n $2 ]] || fail '出力ファイル名が空です。'
            output=$2
            shift 2
            ;;
        --) shift; break ;;
        -*) fail "不明なオプション: $1" ;;
        *) break ;;
    esac
done

if (( $# != 1 )); then
    usage >&2
    exit 2
fi

source_file=$1
[[ -f $source_file && -r $source_file ]] || fail "入力ファイルを読み込めません: $source_file"
# 先頭が '-' のファイル名もコンパイラのオプションとして解釈させない。
[[ $source_file == /* ]] || source_file="./$source_file"

for tool in cobc gcc; do
    command -v "$tool" >/dev/null 2>&1 ||
        fail "$tool がありません。sudo apt-get install gnucobol gcc を実行してください。"
done

if [[ -z $output ]]; then
    repo_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    filename="$(basename -- "$source_file")"
    output="$repo_dir/target/cobol/bin/${filename%.*}"
fi
[[ $output == /* ]] || output="./$output"
[[ ! $source_file -ef $output ]] || fail '出力先に入力ファイルは指定できません。'
[[ ! -d $output ]] || fail "出力先がディレクトリです: $output"
mkdir -p -- "$(dirname -- "$output")"

# -x: main を含む実行可能ファイルを生成する。
# COB_CC で C コンパイラを GCC に指定する。cobc が C 生成からリンクまで行う。
COB_CC=gcc cobc -x -Wall "$format" -o "$output" "$source_file"
printf 'コンパイル完了: %s\n' "$output"
