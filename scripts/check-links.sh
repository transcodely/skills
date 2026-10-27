#!/usr/bin/env bash
# Check the links in the skill's markdown.
#
# Only real links are checked: `[text](target)` and the `<https://…>` autolink
# form. Bare URLs inside prose or code are deliberately ignored — an API base
# URL, an RPC path and an `https://example.com/source.mp4` placeholder are not
# pages, and asking a POST-only Connect endpoint for a GET proves nothing.
# Fenced code blocks are stripped before anything is matched.
#
# Two kinds, checked differently:
#
#   * relative links must resolve to a file in this repo. A broken one is a
#     broken repo and always fails.
#   * absolute https:// links are fetched. In --offline mode they are only
#     shape-checked, because a pull request must not go red because somebody
#     else's site had a bad minute.
set -uo pipefail

cd "$(dirname "$0")/.."

OFFLINE=0
[ "${1:-}" = "--offline" ] && OFFLINE=1
[ -n "${CHECK_LINKS_OFFLINE:-}" ] && OFFLINE=1

files=$(find skills -name "*.md"; echo README.md)

fail=0
relative=0
absolute=0
unreachable=0

# strip_code removes fenced code blocks, then inline code spans.
strip_code() {
  awk '/^[[:space:]]*```/{f=!f; next} !f' "$1" | sed 's/`[^`]*`//g'
}

for f in $files; do
  dir=$(dirname "$f")
  body=$(strip_code "$f")

  # Relative markdown links: [text](path), where path has no scheme and is not
  # a bare #anchor. Strip any #fragment before resolving.
  while IFS= read -r target; do
    [ -z "$target" ] && continue
    relative=$((relative + 1))
    resolved="$dir/${target%%#*}"
    if [ ! -e "$resolved" ]; then
      printf 'FAIL %s -> %s (no such file)\n' "$f" "$target"
      fail=1
    fi
  done < <(printf '%s\n' "$body" | grep -oE '\]\([^):[:space:]]+\)' | sed -E 's/^\]\(//; s/\)$//' | grep -v '^#')

  # Absolute links, in either markdown form.
  while IFS= read -r url; do
    [ -z "$url" ] && continue
    absolute=$((absolute + 1))
    case "$url" in
      https://*) ;;
      *) printf 'FAIL %s -> %s (not https)\n' "$f" "$url"; fail=1; continue ;;
    esac
    [ "$OFFLINE" -eq 1 ] && continue

    code=$(curl -sS -o /dev/null -w '%{http_code}' -L --max-time 20 "$url" || echo 000)
    case "$code" in
      2*|3*) ;;
      000) printf 'WARN %s -> %s (unreachable)\n' "$f" "$url"; unreachable=$((unreachable + 1)) ;;
      *) printf 'FAIL %s -> %s (HTTP %s)\n' "$f" "$url" "$code"; fail=1 ;;
    esac
  done < <(
    {
      printf '%s\n' "$body" | grep -oE '\]\(https://[^) ]+\)' | sed -E 's/^\]\(//; s/\)$//'
      printf '%s\n' "$body" | grep -oE '<https://[^> ]+>' | sed -E 's/^<//; s/>$//'
    } | sort -u
  )
done

echo
echo "checked $relative relative and $absolute absolute links"

# Without these the script passes vacuously the moment a matcher drifts.
if [ "$relative" -eq 0 ]; then
  echo "FAIL matched no relative links at all — the matcher has drifted"
  exit 1
fi
if [ "$absolute" -eq 0 ]; then
  echo "FAIL matched no absolute links at all — the matcher has drifted"
  exit 1
fi
# One unreachable host is somebody else's bad minute and only warns. Every
# host unreachable is no network at all, and a link check that fetched nothing
# has checked nothing.
if [ "$OFFLINE" -eq 0 ] && [ "$unreachable" -eq "$absolute" ]; then
  echo "FAIL every absolute link was unreachable — no network, so nothing was checked"
  exit 1
fi
exit "$fail"
