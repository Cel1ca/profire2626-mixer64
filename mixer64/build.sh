#!/bin/sh
# Builds the offline renderer. Usage: mixer64/build.sh
set -e; cd "$(dirname "$0")"; mkdir -p build build/png
clang -arch x86_64 -mmacosx-version-min=10.13 -fobjc-arc -O1 -Wall -Wno-unused-function -framework Cocoa src/*.m test/render.m -o build/render
echo built
