#!/usr/bin/env bash
# LOME 一键本地检查：与 .github/workflows/ci.yml 同序同参。
# 用法：bash tool/check.sh（Windows Git Bash / Linux / macOS 均可）
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

step() { printf '\n==> %s\n' "$1"; }

step '1/7 后端测试 (57 条)'
(cd cloudbase && npm test)

step '2/7 共享代码一致性'
(cd cloudbase && node tools/sync-common.js --check)

step '3/7 慢信生成文件同步'
(cd cloudbase && node tools/sync-slow-letters.js --check)

step '4/7 Agent 生成文件同步'
(cd cloudbase && node tools/sync-agent.js --check)

step '5/7 Flutter 静态分析'
flutter analyze

step '6/7 Dart 格式检查'
dart format --output=none --set-exit-if-changed lib test

step '7/7 Flutter 测试'
flutter test

printf '\n全部检查通过。\n'
