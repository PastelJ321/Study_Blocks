#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
export CLANG_MODULE_CACHE_PATH="$PWD/.build/ModuleCache"
export SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/ModuleCache"
swift test --build-system native --disable-sandbox --cache-path .build/cache --config-path .build/config --security-path .build/security
probe_directory=$(swift build --build-system native --disable-sandbox --cache-path .build/cache --config-path .build/config --security-path .build/security --show-bin-path)
probe="$probe_directory/PersistenceProbe"
mkdir -p build/QA
folder=$(mktemp -d "$PWD/build/QA/persistence.XXXXXX")
"$probe" write "$folder/Study.store"
"$probe" read "$folder/Study.store"

python3 -m unittest discover -s Tests/BuildTests -v
