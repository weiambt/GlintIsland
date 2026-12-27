#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc -warnings-as-errors Sources/{Session,Monitor,CodexHook}.swift Tests/Checks.swift -o .build/checks
.build/checks "$@"
