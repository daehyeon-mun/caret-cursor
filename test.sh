#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
swiftc Sources/Motion.swift Tests/MotionTests.swift -o build/motion-tests
build/motion-tests
swiftc -O Sources/{Motion,Toy}.swift Tests/RenderTests.swift -o build/render-tests
build/render-tests
