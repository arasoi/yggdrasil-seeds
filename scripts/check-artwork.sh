#!/usr/bin/env bash
# Fails unless every seed bundle ships real icon, logo and banner artwork.
#
#   bash scripts/check-artwork.sh [seeds-dir]     # default: seeds
#
# A seed without artwork shows as a striped placeholder card on every
# operator's fleet page, and nothing in `ygg-seed validate` notices: the loader
# accepts a seed with no branding at all. This is the gate for it, run by
# publish.yml before a catalog is packed, and safe to run locally while
# authoring (docs/authoring.md, "Branding").
#
# Per bundle it requires:
#   - branding.icon, branding.logo and branding.banner are all set;
#   - each names a plain file beside seed.yaml (no path separators);
#   - that file is non-empty and really is an image, by content rather than by
#     extension, so a saved HTML error page named icon.png is caught;
#   - the top-level `icon:` emoji is not used (it is a placeholder for a seed
#     that has no art yet, and setting both is a validation error anyway).
#
# It reads the branding block itself instead of loading the seed, so it is
# independent of any ygg-seed version. Line endings are tolerated: a seed
# saved with CRLF must not turn "icon.png" into "icon.png\r".
set -euo pipefail

dir="${1:-seeds}"
if [ ! -d "$dir" ]; then
  echo "check-artwork: no such directory: $dir" >&2
  exit 2
fi

checked=0
problems=0

fail() {
  echo "  $1" >&2
  problems=$((problems + 1))
}

# field_value prints the value of branding.<key>, or nothing. $1 is the seed's
# text with CRs removed and $2 the key. The branding block runs from
# `branding:` to the next unindented, non-comment line; a trailing comment and
# surrounding quotes are dropped. The text is read through a here-string,
# never a pipe: under pipefail a reader that stops early (grep -q) would
# otherwise turn its upstream's SIGPIPE into a failure.
field_value() {
  awk -v key="$2" '
    /^branding:/ { inblock = 1; next }
    inblock && /^[^ \t#]/ { inblock = 0 }
    inblock && !found {
      line = $0
      if (match(line, "^[ \t]+" key ":[ \t]*")) {
        v = substr(line, RLENGTH + 1)
        sub(/[ \t]+#.*$/, "", v)
        sub(/[ \t]+$/, "", v)
        gsub(/^["\x27]|["\x27]$/, "", v)
        print v
        found = 1
      }
    }' <<< "$1"
}

for bundle in "$dir"/*/; do
  [ -f "${bundle}seed.yaml" ] || continue
  id=$(basename "$bundle")
  checked=$((checked + 1))
  before=$problems
  text=$(tr -d '\r' < "${bundle}seed.yaml")

  if grep -qE '^icon:' <<< "$text"; then
    fail "$id: uses the top-level icon: emoji; ship a real branding.icon instead"
  fi

  for kind in icon logo banner; do
    name=$(field_value "$text" "$kind")
    if [ -z "$name" ]; then
      fail "$id: branding.$kind is not set"
      continue
    fi
    case "$name" in
      */* | *..*)
        fail "$id: branding.$kind must name a file beside seed.yaml, got '$name'"
        continue
        ;;
    esac
    path="${bundle}${name}"
    if [ ! -f "$path" ]; then
      fail "$id: branding.$kind names '$name', which does not exist"
    elif [ ! -s "$path" ]; then
      fail "$id: branding.$kind '$name' is empty"
    else
      mime=$(file -b --mime-type "$path" 2>/dev/null || echo unknown)
      case "$mime" in
        image/*) ;;
        *) fail "$id: branding.$kind '$name' is not an image (detected $mime)" ;;
      esac
    fi
  done

  if [ "$problems" -gt "$before" ]; then
    echo "check-artwork: $id has no usable artwork (see docs/authoring.md, Branding)" >&2
  fi
done

if [ "$checked" -eq 0 ]; then
  echo "check-artwork: no seed bundles found under $dir" >&2
  exit 2
fi
if [ "$problems" -gt 0 ]; then
  echo "check-artwork: $problems problem(s) across $checked bundle(s)" >&2
  exit 1
fi
echo "check-artwork: all $checked bundles ship an icon, a logo and a banner"
