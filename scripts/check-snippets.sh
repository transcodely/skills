#!/usr/bin/env bash
# Syntax-check every snippet in transcodely/reference/snippets/.
#
# This is a syntax gate, not an integration test: nothing here touches the
# network or needs an API key. It catches the failure that actually happens to
# copy-pasteable documentation — a snippet that no longer parses — without
# pretending to prove the snippet still returns what it says it does. That is
# what the fact-check in SKILL.md's footnotes is for.
set -uo pipefail

cd "$(dirname "$0")/.."
SNIPPETS="transcodely/reference/snippets"

fail=0
checked=0

note() { printf '  %s\n' "$*"; }
bad() { printf 'FAIL %s\n' "$*"; fail=1; }

echo "== shell =="
if command -v shellcheck >/dev/null 2>&1; then
  note "shellcheck $(shellcheck --version | awk '/version:/{print $2}')"
else
  note "shellcheck not installed — falling back to bash -n (syntax only)"
fi
for f in "$SNIPPETS"/*.sh; do
  checked=$((checked + 1))
  if ! bash -n "$f"; then
    bad "$f (bash -n)"
    continue
  fi
  if command -v shellcheck >/dev/null 2>&1; then
    # SC2016: the curl bodies deliberately keep single quotes around JSON and
    # splice variables in; that is the shape, not a mistake.
    shellcheck --severity=warning --exclude=SC2016 "$f" || bad "$f (shellcheck)"
  fi
done

echo "== javascript =="
if command -v node >/dev/null 2>&1; then
  note "node $(node --version)"
  for f in "$SNIPPETS"/*.js; do
    checked=$((checked + 1))
    # --check parses as an ES module when the file has import/export syntax.
    node --check "$f" || bad "$f (node --check)"
  done
else
  bad "node is not installed — cannot check the JavaScript snippets"
fi

echo "== python =="
PY=$(command -v python3 || command -v python || true)
if [ -n "$PY" ]; then
  note "$("$PY" --version 2>&1)"
  for f in "$SNIPPETS"/*.py; do
    checked=$((checked + 1))
    "$PY" -m py_compile "$f" || bad "$f (py_compile)"
  done
  find "$SNIPPETS" -name '__pycache__' -type d -exec rm -rf {} + 2>/dev/null
else
  bad "python is not installed — cannot check the Python snippets"
fi

echo
if [ "$checked" -eq 0 ]; then
  echo "FAIL checked 0 snippets — the globs matched nothing"
  exit 1
fi

if [ "$fail" -ne 0 ]; then
  echo "checked $checked snippets, some failed"
  exit 1
fi
echo "checked $checked snippets, all parse"
