#!/usr/bin/env bash
# Runs check.sh on one small repository per example.
#
#   fail  has to be found
#   pass  is normal text and must not be found
#   miss  hides text and is known to get through
#
# Contents go through printf, so no invisible character is in this file.
set -euo pipefail
export LC_ALL=C.UTF-8

check=$(cd "$(dirname "$0")" && pwd)/check.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failures=0

report() {
  echo "$1: $2"
  [[ $1 == ok ]] || failures=$((failures + 1))
}

# new_repo DIR FILE CONTENT
new_repo() {
  git init -q "$1"
  # shellcheck disable=SC2059
  printf "$3" > "$1/$2"
  git -C "$1" add .
}

while read -r want name content; do
  [[ -z $want || $want == '#'* ]] && continue
  repo=$tmp/$name
  new_repo "$repo" sample.txt "$content"
  status=0
  output=$(cd "$repo" && "$check" 2>&1) || status=$?
  case $want in
    fail) [[ $status -eq 1 && $output == *sample.txt:1:* ]] && got=ok || got=FAILED ;;
    pass | miss) [[ $status -eq 0 ]] && got=ok || got=FAILED ;;
    *) got=FAILED ;;
  esac
  report "$got" "$want $name (exit $status)"
done <<'EXAMPLES'
fail bidi-override              a\u202Eb
fail bidi-isolate               \u2066a\u2069
fail left-to-right-mark         a\u200Eb
fail right-to-left-mark         a\u200Fb
fail arabic-letter-mark         a\u061Cb
fail zero-width-space           a\u200Bb
fail word-joiner                a\u2060b
fail invisible-times            a\u2062b
fail hangul-filler              {\u3164}
fail hangul-half-width-filler   {\uFFA0}
fail hangul-jamo-filler         {\u115F\u1160}
fail private-use                '\uE000\uF8FF'
fail private-use-plane-15       '\U000F0001'
fail private-use-plane-16       '\U0010FFFD'
fail tags                       a\U000E0041\U000E0042
fail tags-after-flag            \U0001F3F4\U000E0068\U000E0069\U000E007F
fail joiners-in-a-row           a\u200C\u200D
fail selectors-in-a-row         a\uFE00\U000E0101\uFE0F
fail selectors-in-kanji         \u845B\U000E0100\U000E0101
fail selector-after-ascii       e\U000E0100v\U000E0101
fail selector-joiner-in-turn    \u845B\U000E0100\u200D\U000E0101\u200D
fail not-utf-8                  \xFF\u202E

pass ascii                      hello
pass japanese                   \u3053\u3093\u306B\u3061\u306F
pass kanji-variant              \u845B\U000E0100\u57CE
pass heart                      \u2764\uFE0F
pass keycaps                    1\uFE0F\u20E3#\uFE0F\u20E3
pass family                     \U0001F468\u200D\U0001F469\u200D\U0001F467
pass rainbow-flag               \U0001F3F3\uFE0F\u200D\U0001F308
pass persian-non-joiner         \u0645\u06CC\u200C\u062E\u0648\u0627\u0647\u0645
pass empty

# Not hidden text, but found. The three flags are made of tags.
fail flag-of-england            \U0001F3F4\U000E0067\U000E0062\U000E0065\U000E006E\U000E0067\U000E007F

miss selector-after-each-kanji  \u845B\U000E0100\u845B\U000E0101
miss spaces-and-tabs            a\x20\t\x20\t
miss nul-byte                   \x00\u202E
miss encoded-code               eval(atob("YWxlcnQoMSk="))
EXAMPLES

repo=$tmp/attributes
new_repo "$repo" sample.txt 'a\u202Eb'
printf '* binary\n' > "$repo/.gitattributes"
git -C "$repo" add .
status=0
(cd "$repo" && "$check") > /dev/null 2>&1 || status=$?
[[ $status -eq 1 ]] && got=ok || got=FAILED
report "$got" "fail marked-as-binary (exit $status)"

mkdir "$tmp/no-repository"
status=0
(cd "$tmp/no-repository" && GIT_CEILING_DIRECTORIES=$tmp "$check") > /dev/null 2>&1 || status=$?
[[ $status -gt 1 ]] && got=ok || got=FAILED
report "$got" "error outside a repository (exit $status)"

if [[ $failures -gt 0 ]]; then
  echo "$failures failed"
  exit 1
fi
