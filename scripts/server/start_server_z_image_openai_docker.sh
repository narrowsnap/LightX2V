#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
image="${IMAGE:-lightx2v/lightx2v:26011201-cu128}"
models_root="${MODELS_ROOT:-/mnt/data/users/zhouyang/animate}"
model_path="${MODEL_PATH:-/workspace/models/Z-Image}"
config_json="${CONFIG_JSON:-/workspace/LightX2V/configs/z_image/z_image_t2i_offload_torch_sdpa.json}"
port="${PORT:-8000}"
host="${HOST:-0.0.0.0}"
public_base_url="${PUBLIC_BASE_URL:-}"
cache_dir="${CACHE_DIR:-/workspace/LightX2V/server_cache}"
extra_docker_args="${EXTRA_DOCKER_ARGS:-}"

docker run --rm --gpus all --ipc=host \
  -p "${port}:${port}" \
  -e LIGHTX2V_HOST="${host}" \
  -e LIGHTX2V_PORT="${port}" \
  -e LIGHTX2V_CACHE_DIR="${cache_dir}" \
  -e LIGHTX2V_PUBLIC_BASE_URL="${public_base_url}" \
  -v "${repo_root}:/workspace/LightX2V" \
  -v "${models_root}:/workspace/models" \
  ${extra_docker_args} \
  "${image}" \
  bash -lc "
export lightx2v_path=/workspace/LightX2V
export model_path=${model_path}
source /workspace/LightX2V/scripts/base/base.sh
python -m lightx2v.server \
  --host ${host} \
  --port ${port} \
  --model_cls z_image \
  --task t2i \
  --model_path ${model_path} \
  --config_json ${config_json}
"
