#!/usr/bin/env bash
# Checks every module, or the ones named: its layout, its formatting, that it
# is valid, and its tests. The AWS provider is mocked, so it needs no
# credentials and creates nothing.
#
#   scripts/test.sh
#   scripts/test.sh ssm-parameter sqs-queue
set -euo pipefail
cd "$(dirname "$0")/.."

# One copy of the provider for every module. The lock files are not kept, so
# a cached provider may be used without one.
export TF_PLUGIN_CACHE_DIR="${TF_PLUGIN_CACHE_DIR:-$PWD/.cache/providers}"
export TF_PLUGIN_CACHE_MAY_BREAK_DEPENDENCY_LOCK_FILE=1
mkdir -p "$TF_PLUGIN_CACHE_DIR"

if [ $# -eq 0 ]; then
  for dir in modules/*/; do
    set -- "$@" "$(basename "$dir")"
  done
fi

failed=()
check() {
  local dir=modules/$1 file

  for file in README.md VERSION main.tf outputs.tf variables.tf versions.tf; do
    [ -f "$dir/$file" ] || { echo "$dir has no $file"; return 1; }
  done
  # A package holds the .tf files at the module's root and nothing else, so a
  # module that calls another, or reads a file beside it, would not run.
  if grep -nE '^[[:space:]]*module[[:space:]]+"' "$dir"/*.tf; then
    echo "$dir calls another module, which its package would not hold"
    return 1
  fi
  if grep -nF 'path.module' "$dir"/*.tf; then
    echo "$dir reads a file its package would not hold"
    return 1
  fi

  tofu -chdir="$dir" fmt -check -diff -recursive &&
    tofu -chdir="$dir" init -backend=false -input=false -no-color >/dev/null &&
    tofu -chdir="$dir" validate -no-color &&
    tofu -chdir="$dir" test -no-color
}

for name in "$@"; do
  echo "::group::$name"
  check "$name" || failed+=("$name")
  echo "::endgroup::"
done

if [ ${#failed[@]} -gt 0 ]; then
  echo "failed: ${failed[*]}"
  exit 1
fi
echo "every module passed: $*"
