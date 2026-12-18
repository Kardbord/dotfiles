# Godot Engine (installed via flatpak, org.godotengine.Godot).
#
# Code editing happens in neovim (see the gdscript integration in
# ~/.config/nvim); these helpers cover the terminal side: opening the editor
# (which also serves the GDScript language server on localhost:6005 for
# nvim-lspconfig's gdscript client) and running the project.

# Skip godot for now. Use the vendored version.
return

_GODOT_FLATPAK=org.godotengine.Godot

_godot_flatpak_ensure_deps() {
  _ensure_flatpak || return 1
  if ! flatpak info "${_GODOT_FLATPAK}" &>/dev/null; then
    echo "[godot] ${_GODOT_FLATPAK} is not installed via flatpak." >&2
    return 1
  fi
}

# Passthrough to the Godot binary. Bare `godot` opens the Project Manager;
# CLI flags pass through unchanged (e.g. `godot --headless --export-release ...`).
godot() {
  _godot_flatpak_ensure_deps || return 1
  # --filesystem grants read/write on the project dir (mirrors the PWD grants
  # used by the other dev-tool flatpak wrappers in 98-flatpak.sh).
  flatpak run --filesystem="${PWD}" "${_GODOT_FLATPAK}" "$@"
}

# Open the project in the current directory in the Godot editor. Also serves
# the GDScript LSP (localhost:6005) that neovim's gdscript client connects to.
# Keep this open while editing .gd files in neovim for completions/diagnostics.
godot-editor() {
  godot --editor --path "${1:-$PWD}" "$@"
}

# Run the project in the current directory from the terminal.
godot-run() {
  godot --path "${1:-$PWD}" "$@"
}
