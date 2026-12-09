#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/code-downloads Resources/CodeRuntime
npm ci --prefix scripts/code --ignore-scripts
R=Resources/CodeRuntime
node scripts/code/build-editor.cjs
rm -rf "$R/pyright"
cp -R scripts/code/node_modules/pyright "$R/pyright"
cp scripts/code/node_modules/opencode-darwin-arm64/bin/opencode "$R/opencode"
cp scripts/code/node_modules/opencode-ai/LICENSE "$R/OpenCode-LICENSE"
cp scripts/code/node_modules/monaco-editor/LICENSE "$R/Monaco-LICENSE"
cp scripts/code/node_modules/dompurify/LICENSE "$R/DOMPurify-LICENSE"
URL=https://nodejs.org/dist/v22.23.5/node-v22.23.5-darwin-arm64.tar.gz
curl -fL "$URL" -o .build/code-downloads/node.tar.gz
printf '%s\n' 'e7131995759b61a0170b646010d2ad35a5d37b4cb0d471f3e8317eac6f742f3d  .build/code-downloads/node.tar.gz' | shasum -a 256 -c -
tar -xzf .build/code-downloads/node.tar.gz -C .build/code-downloads
cp .build/code-downloads/node-v22.23.5-darwin-arm64/bin/node "$R/node"
cp .build/code-downloads/node-v22.23.5-darwin-arm64/LICENSE "$R/Node-LICENSE"
find "$R" -name '*.map' -delete
