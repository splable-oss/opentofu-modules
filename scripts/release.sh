#!/usr/bin/env bash
# Releases each module at the version its VERSION file says, as the tag
# <name>/v<version>.
#
#   scripts/release.sh            says what a merge would release, and fails if
#                                 a module changed and its version did not
#   scripts/release.sh --publish  makes the tags and releases. The workflow on
#                                 main runs this, and nobody else should.
#
# A tag that exists is never touched, so running it again is safe.
set -euo pipefail
cd "$(dirname "$0")/.."

publish=false
case "${1:-}" in
  "") ;;
  --publish) publish=true ;;
  *) echo "usage: scripts/release.sh [--publish]" >&2; exit 2 ;;
esac

exists() { git rev-parse --quiet --verify "refs/tags/$1^{commit}" >/dev/null; }

status=0
release=()
for dir in modules/*/; do
  name=$(basename "$dir")
  version=$(cat "modules/$name/VERSION")
  if ! [[ $version =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
    echo "$name: VERSION is \"$version\", and should be such as 1.2.0"
    status=1
    continue
  fi
  tag=$name/v$version

  if exists "$tag"; then
    # Its package is its .tf files, so a change to anything else in the
    # module needs no release.
    if git diff --quiet "refs/tags/$tag" -- ":(glob)modules/$name/*.tf"; then
      echo "$name: $tag is released"
    else
      echo "$name: has changed since $tag, so raise modules/$name/VERSION"
      status=1
    fi
    continue
  fi

  latest=$(git tag --list "$name/v*" | sed "s|^$name/v||" | sort -V | tail -1)
  if [ -n "$latest" ] && [ "$(printf '%s\n' "$latest" "$version" | sort -V | tail -1)" != "$version" ]; then
    echo "$name: VERSION is $version, which is before the last release, $latest"
    status=1
    continue
  fi
  echo "$name: $tag is to be released"
  release+=("$name $tag ${latest:+$name/v$latest}")
done

# Nothing is released unless everything can be.
if [ $status -ne 0 ] || ! $publish || [ ${#release[@]} -eq 0 ]; then
  exit $status
fi

commit=$(git rev-parse HEAD)
for entry in "${release[@]}"; do
  read -r name tag previous <<<"$entry"
  if [ -n "$previous" ]; then
    notes=$(git log --format='- %s' "refs/tags/$previous..$commit" -- ":(glob)modules/$name/*.tf")
  else
    notes="The first public release of $name."
  fi
  # Not marked as the latest: each module has a latest of its own.
  gh release create "$tag" --target "$commit" --title "$tag" --notes "$notes" --latest=false
done
