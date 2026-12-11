#!/usr/bin/env zsh
# Launch Claude Code backed by the local Qwen4-35B-A3B (3-bit) model in Ollama.
#
# Usage: ./claude-qwen4.sh [extra Claude Code args...]
# Env overrides: QWEN_CTX (default 262144 = 256k), OLLAMA_HOST (default 127.0.0.1:11434)
set -euo pipefail

BASE_MODEL="qwen4-35b-iq3"
CTX="${QWEN_CTX:-262144}"
MODEL="${BASE_MODEL}-ctx$((CTX / 1024))k"
HOST="${OLLAMA_HOST:-127.0.0.1:11434}"
LOG="${TMPDIR:-/tmp}/ollama-serve.log"

command -v ollama >/dev/null || { echo "ollama not found (brew install ollama)" >&2; exit 1; }

# 1. Make sure the Ollama server is running; start it with memory-saving settings if not.
if ! curl -sf "http://${HOST}/api/version" >/dev/null; then
  echo "Starting Ollama server (log: $LOG)..."
  # LLAMA_ARG_SPEC_TYPE=draft-mtp: self-speculative decoding with the model's built-in MTP head
  # (~+55% tok/s on M5 Max, 78 -> 120). Only applies when this script starts the server.
  LLAMA_ARG_SPEC_TYPE=draft-mtp OLLAMA_FLASH_ATTENTION=1 OLLAMA_KV_CACHE_TYPE=q8_0 nohup ollama serve >"$LOG" 2>&1 &
  for _ in {1..40}; do
    curl -sf "http://${HOST}/api/version" >/dev/null && break
    sleep 0.25
  done
  curl -sf "http://${HOST}/api/version" >/dev/null || { echo "Ollama server failed to start; see $LOG" >&2; exit 1; }
fi

# 2. Make sure a variant of the model with the right context length exists.
if ! ollama show "$MODEL" >/dev/null 2>&1; then
  ollama show "$BASE_MODEL" >/dev/null 2>&1 || { echo "Base model $BASE_MODEL not found in Ollama" >&2; exit 1; }
  echo "Creating $MODEL with num_ctx=$CTX..."
  MF="$(mktemp -t qwen4-modelfile)"
  trap 'rm -f "$MF"' EXIT
  printf 'FROM %s\nPARAMETER num_ctx %s\n' "$BASE_MODEL" "$CTX" >"$MF"
  ollama create "$MODEL" -f "$MF"
  rm -f "$MF"; trap - EXIT
fi

# 3. Launch Claude Code against it, in this project folder.
cd "${0:A:h}"
if (( $# )); then
  exec ollama launch claude --model "$MODEL" -- "$@"
else
  exec ollama launch claude --model "$MODEL"
fi
