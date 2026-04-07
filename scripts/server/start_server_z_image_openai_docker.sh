#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
image="${IMAGE:-lightx2v/lightx2v:26011201-cu128}"
models_root="${MODELS_ROOT:-/mnt/data/users/zhouyang/animate}"
model_path="${MODEL_PATH:-/workspace/models/Z-Image}"
config_json="${CONFIG_JSON:-/workspace/LightX2V/configs/z_image/z_image_t2i_offload_torch_sdpa.json}"
port="${PORT:-8000}"
host="${HOST:-0.0.0.0}"
publish_host="${PUBLISH_HOST:-0.0.0.0}"
public_base_url="${PUBLIC_BASE_URL:-}"
cache_dir="${CACHE_DIR:-/workspace/LightX2V/server_cache}"
extra_docker_args="${EXTRA_DOCKER_ARGS:-}"
container_name="${CONTAINER_NAME:-lightx2v-zimage-openai}"
detach="${DETACH:-1}"
restart_policy="${RESTART_POLICY:-unless-stopped}"
remove_existing="${REMOVE_EXISTING:-1}"

if [[ ! -d "${models_root}" ]]; then
  echo "MODELS_ROOT does not exist: ${models_root}" >&2
  exit 1
fi

if [[ "${remove_existing}" == "1" ]] && docker ps -a --format '{{.Names}}' | grep -Fxq "${container_name}"; then
  docker rm -f "${container_name}" >/dev/null
fi

docker_args=(
  run
  --gpus all
  --ipc=host
  --name "${container_name}"
  -p "${publish_host}:${port}:${port}"
  -e LIGHTX2V_HOST="${host}"
  -e LIGHTX2V_PORT="${port}"
  -e LIGHTX2V_CACHE_DIR="${cache_dir}"
  -e LIGHTX2V_PUBLIC_BASE_URL="${public_base_url}"
  -v "${repo_root}:/workspace/LightX2V"
  -v "${models_root}:/workspace/models"
)

if [[ "${detach}" == "1" ]]; then
  docker_args+=(-d --restart "${restart_policy}")
else
  docker_args+=(--rm)
fi

if [[ -n "${extra_docker_args}" ]]; then
  # shellcheck disable=SC2206
  extra_args=( ${extra_docker_args} )
  docker_args+=("${extra_args[@]}")
fi

docker_args+=(
  "${image}"
  bash
  -lc
  "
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
)

docker "${docker_args[@]}"

if [[ "${detach}" == "1" ]]; then
  echo "container=${container_name}"
  echo "listen=http://${publish_host}:${port}"
  if [[ -n "${public_base_url}" ]]; then
    echo "public_base_url=${public_base_url}"
  fi
  echo "health=http://127.0.0.1:${port}/v1/service/status"
fi
