#!/usr/bin/env bash
# Type-check every JavaScript and Python snippet against the PUBLISHED SDK.
#
# check-snippets.sh proves the files parse. It cannot see a snippet that calls
# a method, a field or an export the published package does not have, and that
# is the failure that actually happened: snippets written against SDK master
# called surface no release carried yet. This installs the exact versions the
# snippet headers name from npm and PyPI, then runs tsc (checkJs) over the
# JavaScript and mypy over the Python. It needs the network; it needs no API key
# and calls nothing.
#
# SDK_VERSION is the single floor every snippet header states. Bump it here and
# in the headers together; the header check below fails if they disagree.
set -uo pipefail

cd "$(dirname "$0")/.."
SNIPPETS="$PWD/skills/transcodely/reference/snippets"
SDK_VERSION="0.3.14"

fail=0
bad() { printf 'FAIL %s\n' "$*"; fail=1; }

echo "== snippet headers name the tested SDK floor ($SDK_VERSION) =="
for f in "$SNIPPETS"/*.js; do
  grep -qF "@transcodely/sdk@>=$SDK_VERSION" "$f" || bad "$f does not state @transcodely/sdk@>=$SDK_VERSION"
done
for f in "$SNIPPETS"/*.py; do
  grep -qF "transcodely>=$SDK_VERSION" "$f" || bad "$f does not state transcodely>=$SDK_VERSION"
done

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

echo "== javascript: tsc --checkJs against @transcodely/sdk@$SDK_VERSION =="
mkdir -p "$work/js/snip"
(
  cd "$work/js" || exit 1
  npm init -y >/dev/null
  npm install --silent --no-audit --no-fund \
    "@transcodely/sdk@$SDK_VERSION" typescript@5.6.3 @types/node@22 express@4 @types/express@4 >/dev/null
) || bad "npm install failed"
for f in "$SNIPPETS"/*.js; do
  cp "$f" "$work/js/snip/$(basename "${f%.js}").mjs"
done
cat > "$work/js/tsconfig.json" <<'JSON'
{
  "compilerOptions": {
    "allowJs": true, "checkJs": true, "noEmit": true,
    "module": "nodenext", "moduleResolution": "nodenext", "target": "es2022",
    "skipLibCheck": true
  },
  "include": ["snip/*.mjs"]
}
JSON
(cd "$work/js" && npx --no-install tsc -p .) || bad "tsc found errors in the JavaScript snippets"

echo "== python: mypy against transcodely==$SDK_VERSION =="
PY=$(command -v python3 || command -v python)
"$PY" -m venv "$work/py" || bad "python venv failed"
"$work/py/bin/pip" install --quiet --disable-pip-version-check \
  "transcodely==$SDK_VERSION" flask mypy==1.13.0 types-protobuf >/dev/null || bad "pip install failed"
# --no-incremental: a warm mypy cache has been seen to hide attribute errors.
"$work/py/bin/mypy" --no-incremental --cache-dir=/dev/null "$SNIPPETS" || bad "mypy found errors in the Python snippets"

echo
if [ "$fail" -ne 0 ]; then
  echo "the snippets do not type-check against the published SDK $SDK_VERSION"
  exit 1
fi
echo "every snippet type-checks against the published SDK $SDK_VERSION"
