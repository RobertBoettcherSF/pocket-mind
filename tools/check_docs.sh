#!/bin/sh
# docs gate: glossary, UI target names, release channels, feedback table.
set -e
cd "$(dirname "$0")/.."
fail() { echo "docs: $*"; exit 1; }

[ -f docs/GLOSSARY.md ] || fail "missing docs/GLOSSARY.md"
grep -q '| Term |' docs/GLOSSARY.md || fail "glossary has no table"
awk -F'|' 'NR>2 && $2 ~ /[^[:space:]]/ { n++ } END { if (n < 1) exit 1 }' docs/GLOSSARY.md \
  || fail "glossary has no entry"

if [ -d docs/ui-target ]; then
  [ -f docs/ui-target/README.md ] || fail "ui-target has no README"
  for f in docs/ui-target/*; do
    base=$(basename "$f")
    [ "$base" = "README.md" ] && continue
    grep -q "$base" docs/ui-target/README.md || fail "ui-target README does not name $base"
  done
fi

if [ -f docs/RELEASE-CHANNELS.md ]; then
  live=0
  while IFS= read -r line; do
    case "$line" in
      "- "*)
        rest=${line#"- "}
        name=${rest%%:*}
        state=$(printf '%s' "${rest#*:}" | awk '{print $1}')
        case "$name" in
          web|itch|steam|google-play|app-store|email|youtube|github) ;;
          *) fail "unknown channel $name" ;;
        esac
        case "$state" in
          live) live=1 ;;
          planned|none) ;;
          *) fail "bad state on $line" ;;
        esac
        ;;
    esac
  done < docs/RELEASE-CHANNELS.md
  if [ "$live" -eq 1 ]; then
    [ -f docs/FEEDBACK.md ] || fail "live channel but no docs/FEEDBACK.md"
    grep -q '| Date | Channel | Link | Paraphrase | Category | Action | Status |' docs/FEEDBACK.md \
      || fail "feedback header"
    awk -F'|' '
      found && $2 ~ /---/ { next }
      found && NF > 1 {
        n = 0
        for (i = 2; i < NF; i++) n++
        if (n != 7) { print "bad cells"; exit 1 }
        cat = $6; st = $8
        gsub(/ /, "", cat); gsub(/ /, "", st)
        if (cat !~ /^(bug|request|praise|complaint|other)$/) { print "bad category"; exit 1 }
        if (st !~ /^(open|done)$/) { print "bad status"; exit 1 }
      }
      /\| Date \| Channel \| Link \| Paraphrase \| Category \| Action \| Status \|/ { found = 1 }
    ' docs/FEEDBACK.md || fail "feedback row"
  fi
fi
echo "docs ok"
