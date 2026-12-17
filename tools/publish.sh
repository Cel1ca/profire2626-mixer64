#!/bin/sh
# Commits the full local repo and exports it, without original/ and analysis/, to the public copy next to it.
# Usage: tools/publish.sh "message"   Refuses to push if it finds this Mac's user name, e-mail, tokens or original files.
set -e; cd "$(dirname "$0")/.."; PUB="$PWD/../ProFireMixer-github"; M="$1

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
git add -A; git diff --cached --quiet || git commit -qm "$M"
git archive HEAD . ':(exclude)original' ':(exclude)analysis' ':(exclude).gitignore' ':(exclude)README.md' | tar -x -C "$PUB"
git ls-files | grep -vE '^(original|analysis)/' | sort > /tmp/pf_want.$$; cd "$PUB"; git ls-files | sort | comm -23 - /tmp/pf_want.$$ | grep -vE '^(README.md|\.gitignore)$' | while read -r f; do git rm -qf "$f"; done; rm -f /tmp/pf_want.$$
sed -i '' "s|/Users/$USER|/Users/USERNAME|g" disabled/*.plist; git add -A
BAD="$(id -F | tr ' ' '\n' | awk 'length>3' | paste -sd'|' -)|$USER|@gmail|gh[pousr]_[A-Za-z0-9]{20}|github_pat"
if git grep --cached -nIiE "$BAD" -- . ':(exclude)tools/publish.sh'; then echo "PERSONAL DATA OR SECRET: not pushed"; exit 1; fi
if git ls-files | grep -iE '(^|/)original/|(^|/)analysis/|\.(nib|mpffw|icns|pdf)$'; then echo "ORIGINAL FILES: not pushed"; exit 1; fi
git diff --cached --quiet || git commit -qm "$M"
git push -q origin main 2>/dev/null; git fetch -q 2>/dev/null; git status -sb | head -1; git log --oneline -1
