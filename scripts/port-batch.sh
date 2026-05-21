#!/usr/bin/env bash
# port-batch.sh — Discover source files for batch porting
# Usage: port-batch.sh <source_dir> <source_ext> [<target_ext>]
# Example: port-batch.sh src/ .zig .rs
#
# Outputs a JSON array of { "source": "path", "loc": N } entries
# suitable for feeding into the port workflow.

set -euo pipefail

if [ $# -lt 2 ]; then
  echo "Usage: $0 <source_dir> <source_ext> [<target_ext>]" >&2
  echo "  source_dir  — root directory to search" >&2
  echo "  source_ext  — source file extension (e.g., .zig, .go, .py)" >&2
  echo "  target_ext  — target file extension (e.g., .rs, .go) [optional]" >&2
  exit 1
fi

SOURCE_DIR="$1"
SOURCE_EXT="$2"
TARGET_EXT="${3:-}"

if [ ! -d "$SOURCE_DIR" ]; then
  echo "Error: directory '$SOURCE_DIR' does not exist" >&2
  exit 1
fi

FILES=()
while IFS= read -r -d '' file; do
  FILES+=("$file")
done < <(find "$SOURCE_DIR" -name "*${SOURCE_EXT}" -type f -readable -print0 2>/dev/null | sort -z)

echo "["
for i in "${!FILES[@]}"; do
  file="${FILES[$i]}"
  loc=$(wc -l < "$file" | tr -d ' ')
  if [ "$i" -gt 0 ]; then
    echo ","
  fi
  printf '  { "source": "%s", "loc": %d }' "$file" "$loc"
done
echo ""
echo "]"

# Print summary to stderr
echo "# Found ${#FILES[@]} ${SOURCE_EXT} files in $SOURCE_DIR" >&2
