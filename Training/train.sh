#!/bin/bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$HERE"

echo "== Checking for swiftc =="
if ! command -v swiftc >/dev/null 2>&1; then
    echo "swiftc not found."
    exit 1
fi
swiftc --version

echo "== Compiling training tool =="
swiftc -O \
    -framework CreateML \
    -framework Foundation \
    train.swift \
    -o train_classifier

echo "== Running training =="
./train_classifier
