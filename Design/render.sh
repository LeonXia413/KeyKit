#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
bin="$(mktemp -d)/glass"
swiftc -O Design/Mark.swift Design/main.swift -o "$bin"
SVG_OUT=Sources/AppIcon.icon/Assets/K-glyph.svg "$bin"
