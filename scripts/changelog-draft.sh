#!/usr/bin/env bash
# Drafts the next version for CHANGELOG.md: today's name for it (2026.12.20,
# or 2026.12.20.1 when that one exists) and one line per commit made since the
# last version, from the commit titles, oldest first. A commit that changed
# only CHANGELOG.md is left out.
#
#   scripts/changelog-draft.sh           print the draft
#   scripts/changelog-draft.sh --write   put it at the top of CHANGELOG.md
#
# The draft is a start, not the entry: merge lines that are one change, drop
# what nobody would notice, then commit it (CONTRIBUTING.md, "Making a
# version"). "The last version" is the commit that added its heading to
# CHANGELOG.md, so no tags are needed to find it.
set -euo pipefail

cd "$(dirname "$0")/.."
file=CHANGELOG.md

write=false
case "${1:-}" in
    "") ;;
    --write) write=true ;;
    *) echo "usage: $0 [--write]" >&2; exit 2 ;;
esac

[[ -f $file ]] || { echo "$file is not here" >&2; exit 1; }

mapfile -t versions < <(sed -n 's/^## \([0-9]\{4\}\.[0-9]\{2\}\.[0-9]\{2\}\(\.[0-9]\{1,\}\)\{0,1\}\)[[:space:]]*$/\1/p' "$file")

today=$(date +%Y.%m.%d)
next=$today
n=0
while [[ ${#versions[@]} -gt 0 ]] && printf '%s\n' "${versions[@]}" | grep -qxF -- "$next"; do
    n=$((n + 1))
    next=$today.$n
done

range=HEAD
if [[ ${#versions[@]} -gt 0 ]]; then
    last=${versions[0]}
    since=$(git log -1 --format=%H -S"## $last" -- "$file")
    if [[ -z $since ]]; then
        echo "The heading of $last is not committed yet: commit $file first." >&2
        exit 1
    fi
    range=$since..HEAD
fi

changes=$(git log --reverse --no-merges --format='- %s' "$range" -- . ":(exclude)$file")
if [[ -z $changes ]]; then
    echo "Nothing changed since ${last:-the start}." >&2
    exit 1
fi

draft=$(printf '## %s\n\n%s\n' "$next" "$changes")

if ! $write; then
    printf '%s\n' "$draft"
    exit 0
fi

# Above the newest version, or at the end of a file that has none yet. The
# draft goes through the environment: `awk -v` would read a backslash in a
# commit title as an escape. Copied back with `cat`, so the file keeps its mode.
tmp=$(mktemp)
DRAFT=$draft awk '
    !done && /^## [0-9][0-9][0-9][0-9]\.[0-9][0-9]\.[0-9][0-9]/ { print ENVIRON["DRAFT"]; print ""; done = 1 }
    { print }
    END { if (!done) { print ""; print ENVIRON["DRAFT"] } }
' "$file" > "$tmp"
cat "$tmp" > "$file"
rm -f "$tmp"
echo "Added $next to $file: tidy it, then commit it."
