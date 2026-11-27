#!/usr/bin/env bash
set -euo pipefail

export PATH="$PATH:$HOME/.pub-cache/bin"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROTO_DIR="$SCRIPT_DIR"
PROTO_FILE="$PROTO_DIR/chat_protocol.proto"
DART_OUT_DIR="$SCRIPT_DIR/../clients/mobile/lib/core/network/proto"
PYTHON_OUT_DIR="$SCRIPT_DIR/../tests/proto"

if [ -d "$SCRIPT_DIR/../../shared/tests" ]; then
  PYTHON_OUT_DIR="$SCRIPT_DIR/../../shared/tests"
fi

if ! command -v protoc >/dev/null 2>&1; then
  echo "error: protoc not found in PATH" >&2
  exit 1
fi

if ! command -v protoc-gen-dart >/dev/null 2>&1; then
  echo "error: protoc-gen-dart not found in PATH (expected in \$HOME/.pub-cache/bin)" >&2
  exit 1
fi

mkdir -p "$PYTHON_OUT_DIR" "$DART_OUT_DIR"

protoc \
  --proto_path="$PROTO_DIR" \
  --python_out="$PYTHON_OUT_DIR" \
  --dart_out="$DART_OUT_DIR" \
  "$PROTO_FILE"

echo "Compiled $PROTO_FILE -> Python ($PYTHON_OUT_DIR) and Dart ($DART_OUT_DIR)"
