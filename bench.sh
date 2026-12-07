#!/bin/bash
set -x
MODEL_URL="$1"
NAME="$2"
sudo apt-get update -qq >/dev/null 2>&1
sudo apt-get install -y -qq jq >/dev/null 2>&1
curl -sL "https://api.github.com/repos/ggml-org/llama.cpp/releases?per_page=3" -o rels.json
URL=$(jq -r '[.[].assets[] | select(.name|test("bin-ubuntu-x64\\.tar\\.gz$")) | .browser_download_url][0]' rels.json)
echo "LLAMA_ASSET=$URL"
curl -sL "$URL" -o llama.tar.gz
mkdir -p llama && tar xzf llama.tar.gz -C llama
ls -R llama | head -30
CLI=$(find llama -name llama-cli -type f | head -1)
BENCH=$(find llama -name llama-bench -type f | head -1)
chmod +x "$CLI" "$BENCH" 2>/dev/null
export LD_LIBRARY_PATH="$(dirname "$CLI"):$(dirname "$CLI")/lib:${LD_LIBRARY_PATH}"
echo "=== HOST"; nproc; free -g | head -2; echo "=== DOWNLOAD $NAME"
curl -sL -o model.gguf "$MODEL_URL"; ls -l model.gguf
echo "=== BENCH"
"$BENCH" -m model.gguf -p 314 -n 64 -t $(nproc) -r 2 2>&1 | tail -20
for i in 1 2 3; do
  echo "=== MSG $i"
  { printf '<|im_start|>system\n%s<|im_end|>\n' "$(cat sys.txt)"; printf '<|im_start|>user\n%s<|im_end|>\n' "$(cat m$i.txt)"; printf '<|im_start|>assistant\n'; } > p$i.txt
  /usr/bin/time -f "WALL_SECONDS %e" "$CLI" -m model.gguf -f p$i.txt -n 220 --temp 0.7 --no-display-prompt -t $(nproc) 2>&1 | tail -30
done
