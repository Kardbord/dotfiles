#!/bin/bash
# tool: godot
# description: Runs `godot` headless with a read-only argument allowlist — `--version`/`--help`, `--check-only --script <file>` syntax checks, `--validate-extension-api`, and `--import`/`--editor --quit` project load checks. Export, doc-generation, and GDScript-execution flags are rejected. Note `--import` writes the `.godot/` import cache.
# timeout: 300000
# detect: project.godot,export_presets.cfg,*.gd
# param: args string required The arguments to pass to `godot`.

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/include/check_dependencies.sh"

check_dependencies godot

# This tool exists so the agent can inspect a Godot project instead of
# building, exporting, or running it. Only the flags below reach the engine;
# everything else is rejected (default-deny), so a new engine flag cannot
# silently become an escape hatch. `--headless` is added when absent.
#
# `--import` writes the .godot/ import cache into the project even though it
# is a load check; everything else here is strictly read-only.
allowed_bool=(--version --help -h --verbose --quiet --upwards --headless
  --check-only --import --quit --editor -e)
allowed_value=(--path --script -s --validate-extension-api --quit-after)

die() {
  echo "ERROR: $*" >&2
  exit 1
}

is_allowed_bool() {
  local candidate=$1 flag
  for flag in "${allowed_bool[@]}"; do
    [[ $candidate == "$flag" ]] && return 0
  done
  return 1
}

args=("$@")
count=${#args[@]}
((count > 0)) || die "no arguments given; nothing to do"

saw_check_only=0
saw_script=0
saw_headless=0
saw_quit=0
saw_import=0
saw_editor=0
engine_args=()

i=0
while ((i < count)); do
  arg=${args[$i]}
  i=$((i + 1))

  # Value flags consume their value here, so a value that is not a flag
  # (`--path --weird-dir`) is never re-validated as one.
  value_flag=""
  for flag in "${allowed_value[@]}"; do
    if [[ $arg == "$flag" || $arg == "$flag"=* ]]; then
      value_flag=$flag
      break
    fi
  done

  if [[ -n $value_flag ]]; then
    if [[ $arg == "$value_flag" ]]; then
      ((i < count)) || die "'$value_flag' requires a value"
      value=${args[$i]}
      i=$((i + 1))
    else
      value=${arg#"$value_flag="}
    fi
    [[ -n $value ]] || die "'$value_flag' requires a non-empty value"
    case "$value_flag" in
    --script | -s) saw_script=1 ;;
    --quit-after) saw_quit=1 ;;
    esac
    engine_args+=("$value_flag" "$value")
    continue
  fi

  if ! is_allowed_bool "$arg"; then
    case "$arg" in
    --export-* | --doctool | --no-docbase | --gdextension-docs | --gdscript-docs | --dump-*)
      die "'$arg' writes files; this tool is read-only (exports and doc dumps are out of scope)"
      ;;
    --main-pack* | --write-movie* | --log-file* | --remote-debug* | --debug-server* | --lsp-port* | --resolution* | --position* | --time-scale* | --fixed-fps* | --frame-delay* | --disable-render-loop | --single-window)
      die "'$arg' is not a read-only headless operation"
      ;;
    *)
      die "'$arg' is not on the allowlist (allowed: ${allowed_bool[*]} / value flags: ${allowed_value[*]})"
      ;;
    esac
  fi

  case "$arg" in
  --check-only) saw_check_only=1 ;;
  --headless) saw_headless=1 ;;
  --quit) saw_quit=1 ;;
  --import) saw_import=1 ;;
  --editor | -e) saw_editor=1 ;;
  esac
  engine_args+=("$arg")
done

# `--script` alone runs project code; only the parse-only form is allowed.
if ((saw_script)) && ((! saw_check_only)); then
  die "refusing --script/-s without --check-only: that would execute project code"
fi

# `--editor` without a quit flag blocks on an interactive editor session.
if ((saw_editor)) && ((! saw_quit)) && ((! saw_import)); then
  die "refusing --editor without --quit/--quit-after/--import: it would block on an interactive session"
fi

if ((! saw_headless)); then
  engine_args=(--headless "${engine_args[@]}")
fi

godot "${engine_args[@]}"
