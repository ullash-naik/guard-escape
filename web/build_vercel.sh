#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="$ROOT_DIR/web/dist"
EMSDK_DIR="/tmp/emsdk"
RAYLIB_DIR="/tmp/raylib"
ASSETS_STAGE="/tmp/web_assets"

echo "=== 1. Installing Emscripten SDK ==="
if [ ! -d "$EMSDK_DIR" ]; then
  git clone --depth 1 https://github.com/emscripten-core/emsdk.git "$EMSDK_DIR"
fi
"$EMSDK_DIR/emsdk" install 3.1.64
"$EMSDK_DIR/emsdk" activate 3.1.64
# shellcheck disable=SC1091
source "$EMSDK_DIR/emsdk_env.sh"

echo "=== 2. Building Raylib 5.5 for WebGL2 (PLATFORM_WEB) ==="
if [ ! -d "$RAYLIB_DIR" ]; then
  git clone --branch 5.5 --depth 1 https://github.com/raysan5/raylib.git "$RAYLIB_DIR"
fi
make -C "$RAYLIB_DIR/src" PLATFORM=PLATFORM_WEB GRAPHICS=GRAPHICS_API_OPENGL_ES3 -j"$(nproc)"

echo "=== 3. Staging lightweight web assets (~8 MB) ==="
rm -rf "$ASSETS_STAGE"
mkdir -p "$ASSETS_STAGE/assets/characters" "$ASSETS_STAGE/assets/textures"
cp -r "$ROOT_DIR/assets/textures/"* "$ASSETS_STAGE/assets/textures/"
cp "$ROOT_DIR/assets/characters/Michelle.glb" "$ASSETS_STAGE/assets/characters/"
cp "$ROOT_DIR/assets/characters/Soldier.glb" "$ASSETS_STAGE/assets/characters/"

echo "=== 4. Compiling Guard Escape 3D to WebAssembly ==="
mkdir -p "$OUT_DIR"
emcc -std=gnu99 -O2 -Wall -DPLATFORM_WEB \
  -I"$RAYLIB_DIR/src" \
  "$ROOT_DIR/src/main.c" \
  "$ROOT_DIR/src/render3d.c" \
  "$ROOT_DIR/src/retarget.c" \
  "$ROOT_DIR/src/maze.c" \
  "$ROOT_DIR/src/queue.c" \
  "$ROOT_DIR/src/bfs.c" \
  "$ROOT_DIR/src/bst.c" \
  "$ROOT_DIR/src/audio.c" \
  "$ROOT_DIR/src/astar.c" \
  "$RAYLIB_DIR/src/libraylib.a" \
  -s USE_GLFW=3 \
  -s USE_WEBGL2=1 \
  -s FULL_ES3=1 \
  -s ALLOW_MEMORY_GROWTH=1 \
  -s INITIAL_MEMORY=67108864 \
  -s STACK_SIZE=8388608 \
  -s EXPORTED_FUNCTIONS="['_main','_ge_resize','_malloc']" \
  --shell-file "$ROOT_DIR/web/shell.html" \
  --preload-file "$ASSETS_STAGE/assets@/assets" \
  -o "$OUT_DIR/index.html"

echo "=== 5. Build Output ==="
ls -lh "$OUT_DIR"
