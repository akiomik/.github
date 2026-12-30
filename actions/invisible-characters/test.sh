#!/usr/bin/env bash
# Runs check.sh on one small repository per example.
#
#   fail  has to be found
#   pass  is normal text and must not be found
#   miss  hides text and is known to get through
#
# Contents go through printf, so no invisible character is in this file.
set -euo pipefail
export LC_ALL=C.UTF-8 # for \u and \U in printf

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

# example WANT NAME CONTENT
example() {
  local repo=$tmp/$2 status=0 output got=FAILED
  new_repo "$repo" sample.txt "$3"
  output=$(cd "$repo" && LC_ALL=C "$check" 2>&1) || status=$?
  case $1 in
    fail) [[ $status -eq 1 && $output == *sample.txt:1:* ]] && got=ok ;;
    pass | miss) [[ $status -eq 0 ]] && got=ok ;;
  esac
  report "$got" "$1 $2 (exit $status)"
}

# Characters that have to be found on their own, with both ends of each range
for code in 061C 200B 200E 200F 202A 202E 2060 2064 2066 2069 115F 1160 3164 \
  FFA0 E000 F8FF E0000 E007F F0000 10FFFD; do
  example fail "U+$code" "$(printf '\\U%08X' "0x$code")"
done

while read -r want name content; do
  [[ -z $want || $want == '#'* ]] && continue
  example "$want" "$name" "$content"
done <<'EXAMPLES'
fail non-joiners-in-a-row       \u3042\u200C\u200C
fail joiners-in-a-row           \u3042\u200D\u200D
fail first-selectors-in-a-row   \u3042\uFE00\uFE00
fail last-selectors-in-a-row    \u3042\uFE0F\uFE0F
fail first-supplement-in-a-row  \u3042\U000E0100\U000E0100
fail last-supplement-in-a-row   \u3042\U000E01EF\U000E01EF
fail selector-joiner-selector   \u3042\uFE00\u200C\uFE0F
fail supplement-joiner-mix      \u3042\U000E0100\u200D\U000E01EF
fail joiner-in-a-name           a\u200D
fail non-joiner-in-a-name       a\u200C
fail first-selector-after-ascii !\uFE00
fail last-selector-after-ascii  ~\uFE0E
fail supplement-after-ascii     e\U000E0100
fail last-supplement-after-ascii e\U000E01EF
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

# Found although they hide nothing
fail flag-of-england            \U0001F3F4\U000E0067\U000E0062\U000E0065\U000E006E\U000E0067\U000E007F
fail right-to-left-mark-in-hebrew \u05E9C++\u200F\u05E9

miss selector-after-each-kanji  \u845B\U000E0100\u845B\U000E0101
miss emoji-selector-in-a-name   a\uFE0F
miss grapheme-joiner-in-a-name  a\u034F
miss soft-hyphen                a\u00ADb
miss byte-order-mark            a\uFEFFb
miss spaces-and-tabs            a\x20\t\x20\t
miss nul-byte                   \x00\u202E
miss encoded-code               eval(atob("YWxlcnQoMSk="))
EXAMPLES

# Attributes that make git grep take a text file for a binary one
for attribute in binary working-tree-encoding=UTF-16; do
  repo=$tmp/$attribute
  new_repo "$repo" sample.txt 'a\u202Eb'
  printf '* %s\n' "$attribute" > "$repo/.gitattributes"
  rm "$repo/sample.txt"
  git -C "$repo" checkout --quiet -- sample.txt
  status=0
  (cd "$repo" && "$check") > /dev/null 2>&1 || status=$?
  [[ $status -eq 1 ]] && got=ok || got=FAILED
  report "$got" "fail attribute $attribute (exit $status)"
done

mkdir "$tmp/no-repository"
status=0
(cd "$tmp/no-repository" && GIT_CEILING_DIRECTORIES=$tmp "$check") > /dev/null 2>&1 || status=$?
[[ $status -gt 1 ]] && got=ok || got=FAILED
report "$got" "error outside a repository (exit $status)"

if [[ $failures -gt 0 ]]; then
  echo "$failures failed"
  exit 1
fi
