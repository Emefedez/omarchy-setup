# shellcheck shell=bash
# lmdeck runs local models: MLX on Apple GPUs, llama.cpp (Vulkan/CPU) elsewhere. Recommended on
# Apple Silicon and from 16 GB of RAM (a 24 GB T480s runs 3-8B GGUF models on its iGPU/CPU).
register lmdeck Tools "lmdeck: local LLM server + TUI, Agents+lmdeck bar panel, VS Code provider" \
  '((IS_APPLE || DGPU || RAM_GB >= 16))' true

run_lmdeck() {
  local repo
  repo=$(ensure_repo lmdeck) || return 1
  if ! have cargo; then
    install_packages rustup
    rustup default stable
  fi
  local args=(--service --plugin)
  have code && args+=(--vscode)
  (cd "$repo" && ./install.sh "${args[@]}")
}
