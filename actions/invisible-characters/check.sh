#!/usr/bin/env bash
# Fails when a file tracked in the current Git repository holds invisible
# characters that can hide code from a reader. Prints each file and line.
#
# Every rule has an example in test.sh. Add one there before changing a rule.
set -euo pipefail

rules=(
  # Bidirectional controls, which show text in another order than it runs in
  -e '[\x{061C}\x{200E}\x{200F}\x{202A}-\x{202E}\x{2066}-\x{2069}]'
  # Zero-width space, word joiner and invisible operators
  -e '[\x{200B}\x{2060}-\x{2064}]'
  # Hangul fillers, which are blank but valid in an identifier
  -e '[\x{115F}\x{1160}\x{3164}\x{FFA0}]'
  # Private use, which has no glyph of its own
  -e '[\x{E000}-\x{F8FF}\x{F0000}-\x{10FFFD}]'
  # Tags, which mirror ASCII
  -e '[\x{E0000}-\x{E007F}]'
  # Repeated joiners or variation selectors. One is normal in emoji and kanji
  -e '[\x{200C}\x{200D}]{2,}'
  -e '[\x{FE00}-\x{FE0F}\x{E0100}-\x{E01EF}]{2,}'
  # The two mixed. A selector and a joiner in a row is normal in emoji
  -e '[\x{200C}\x{200D}\x{FE00}-\x{FE0F}\x{E0100}-\x{E01EF}]{3,}'
  # Either one after ASCII, where it can make two names look the same. U+FE0F
  # is left out because keycap emoji use it
  -e '[\x{21}-\x{7E}][\x{200C}\x{200D}\x{FE00}-\x{FE0E}\x{E0100}-\x{E01EF}]'
)

# -I skips binary files. A .gitattributes in the repository could make a text
# file look like one, by marking it or by changing its encoding on checkout. So
# attributes come from the empty tree, and contents from the index.
empty_tree=$(git hash-object -t tree /dev/null)

status=0
LC_ALL=C.UTF-8 git --attr-source="$empty_tree" grep --cached -nIP "${rules[@]}" -- . || status=$?

# git grep exits with 0 on a match, 1 on none and more on an error.
case $status in
  0)
    echo '::error::Invisible characters found. The lines are listed above.'
    exit 1
    ;;
  1) ;;
  *) exit "$status" ;;
esac
