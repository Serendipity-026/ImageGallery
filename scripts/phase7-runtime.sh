#!/bin/zsh

# Shared private artifact directory for Phase 7 performance recording.
# Set PHASE7_ARTIFACTS_DIR to reuse one verified directory across prepare,
# recording, and summarization commands. Without it, each command receives a
# fresh per-user directory from mktemp.

phase7_fail() {
  echo "Phase 7 runtime safety check failed: $1" >&2
  exit 3
}

phase7_validate_private_directory() {
  local directory="$1"
  [[ -d "$directory" && ! -L "$directory" ]] || phase7_fail "not a directory: $directory"
  local owner mode
  owner="$(stat -f '%u' "$directory")"
  mode="$(stat -f '%Lp' "$directory")"
  [[ "$owner" == "$EUID" ]] || phase7_fail "directory is not owned by this user: $directory"
  [[ "$mode" == [0-7][0-7][0-7] ]] || phase7_fail "unexpected directory mode: $directory"
  [[ "${mode[-2]}" == "0" && "${mode[-1]}" == "0" ]] || phase7_fail "directory is accessible by group or other users: $directory"
}

phase7_prepare_artifacts_directory() {
  if [[ -z "${PHASE7_ARTIFACTS_DIR:-}" ]]; then
    PHASE7_ARTIFACTS_DIR="$(mktemp -d -t ImageGallery-Phase7)"
    chmod 700 "$PHASE7_ARTIFACTS_DIR"
  fi
  phase7_validate_private_directory "$PHASE7_ARTIFACTS_DIR"
  export PHASE7_ARTIFACTS_DIR
}

phase7_require_regular_file() {
  local file="$1"
  [[ -f "$file" && ! -L "$file" ]] || phase7_fail "not a regular file: $file"
  [[ "$(stat -f '%u' "$file")" == "$EUID" ]] || phase7_fail "file is not owned by this user: $file"
}

phase7_print_artifacts_directory() {
  echo "Phase 7 artifacts: $PHASE7_ARTIFACTS_DIR"
}
