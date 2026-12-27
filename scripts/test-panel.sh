#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc -target "$(uname -m)-apple-macos14.0" Sources/{Application,CodexHook,Island,Monitor,Session,Watcher}.swift Tests/Panel.swift -o .build/panel-checks
.build/panel-checks
