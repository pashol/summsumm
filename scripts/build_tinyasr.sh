#!/usr/bin/env bash
# Builds the TinyASR engine (https://github.com/dkaraush/tinyasr, Apache-2.0)
# as libtinyasr.so for Android arm64. Usage: build_tinyasr.sh <jniLibs dir>
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
out="$1/arm64-v8a"
commit=c2e03f26442ab2e4b9e14c3919a85eede2f86d84
engine="$root/.tinyasr/$commit"
ndk="${ANDROID_NDK_HOME:-${ANDROID_HOME:-$HOME/Android/Sdk}/ndk/28.2.13676358}"
cargo="${CARGO:-$HOME/.cargo/bin/cargo}"

if [ ! -f "$engine/Cargo.toml" ]; then
  rm -rf "$engine"
  # Sparse: the repository also holds ~1.3 GB of models.
  git clone -q --filter=blob:none --no-checkout https://github.com/dkaraush/tinyasr "$engine"
  git -C "$engine" sparse-checkout set --no-cone '/src/' '/include/' '/Cargo.toml' '/LICENSE'
  git -C "$engine" checkout -q "$commit"
fi

CARGO_TARGET_DIR="$root/.tinyasr/target" \
CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android24-clang" \
RUSTFLAGS="-C link-arg=-Wl,-soname,libtinyasr.so -C link-arg=-Wl,-z,max-page-size=16384" \
  "$cargo" rustc --release --features c-api --lib --crate-type cdylib \
  --target aarch64-linux-android --manifest-path "$engine/Cargo.toml"

mkdir -p "$out"
cp "$root/.tinyasr/target/aarch64-linux-android/release/libtinyasr.so" "$out/"
