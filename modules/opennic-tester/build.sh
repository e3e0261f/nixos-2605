#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_NAME="opennic-tester"

cd "$PROJECT_DIR"

echo "🔨 1. 正在編譯 Rust 專案 ($BIN_NAME)..."
if command -v cargo >/dev/null 2>&1; then
    cargo build --release
else
    nix-shell -p rustc cargo --run "cargo build --release"
fi

echo "📦 2. 正在將二進制執行檔複製到專案根目錄..."
cp "$PROJECT_DIR/target/release/$BIN_NAME" "$PROJECT_DIR/$BIN_NAME"
chmod +x "$PROJECT_DIR/$BIN_NAME"

echo "🧹 3. 正在清理 target 編譯目錄..."
rm -rf "$PROJECT_DIR/target"

echo "🚀 4. 編譯完成，立即啟動並發 DNS 測速..."
echo "--------------------------------------------------------------------------------"
"$PROJECT_DIR/$BIN_NAME"
