#!/usr/bin/env bash
# Downloads the embedding model for library search into assets/rag. It is not in
# the repository because GitHub rejects files over 100 MB.
# multilingual-e5-small (MIT, intfloat), int8 ONNX export by Xenova.
set -euo pipefail
dir="$(cd "$(dirname "$0")/.." && pwd)/assets/rag"
base=https://huggingface.co/Xenova/multilingual-e5-small/resolve/761b726dd34fb83930e26aab4e9ac3899aa1fa78

fetch() { # <remote path> <local name> <sha256>
  if echo "$3  $dir/$2" | sha256sum --check --status 2>/dev/null; then return; fi
  echo "Downloading $2..."
  curl -fL --retry 3 -o "$dir/$2.part" "$base/$1"
  echo "$3  $dir/$2.part" | sha256sum --check --status || {
    rm -f "$dir/$2.part"
    echo "Checksum mismatch for $2" >&2
    exit 1
  }
  mv "$dir/$2.part" "$dir/$2"
}

mkdir -p "$dir"
fetch onnx/model_quantized.onnx e5-small-int8.onnx f80102d3f2a1229f387d3c81909990d8945513e347b0eab049f7de3c6f98c193
fetch tokenizer.json e5-small-tokenizer.json 0b44a9d7b51c3c62626640cda0e2c2f70fdacdc25bbbd68038369d14ebdf4c39
