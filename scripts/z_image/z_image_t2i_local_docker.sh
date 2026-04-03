#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
image="${IMAGE:-lightx2v/lightx2v:26011201-cu128}"
models_root="${MODELS_ROOT:-/mnt/data/users/zhouyang/animate}"
model_path="${MODEL_PATH:-/workspace/models/Z-Image}"
config_json="${CONFIG_JSON:-/workspace/LightX2V/configs/z_image/z_image_t2i_offload_torch_sdpa.json}"
output_path="${OUTPUT_PATH:-/workspace/LightX2V/save_results/z_image_local_docker.png}"
prompt="${PROMPT:-两名年轻亚洲女性站在极简灰色背景前，电影级人像摄影，服装细节清晰，皮肤质感真实，自然柔和光线，高级时尚杂志封面感。}"
negative_prompt="${NEGATIVE_PROMPT:-低质量，模糊，畸形手部，多余手指，重复肢体，文字错误，水印，过曝，过度锐化}"
seed="${SEED:-42}"
aspect_ratio="${ASPECT_RATIO:-16:9}"
extra_docker_args="${EXTRA_DOCKER_ARGS:-}"

mkdir -p "${repo_root}/save_results"

docker run --rm --gpus all --ipc=host \
  -e MODEL_PATH="${model_path}" \
  -e CONFIG_JSON="${config_json}" \
  -e OUTPUT_PATH="${output_path}" \
  -e PROMPT="${prompt}" \
  -e NEGATIVE_PROMPT="${negative_prompt}" \
  -e SEED="${seed}" \
  -e ASPECT_RATIO="${aspect_ratio}" \
  -v "${repo_root}:/workspace/LightX2V" \
  -v "${models_root}:/workspace/models" \
  ${extra_docker_args} \
  "${image}" \
  bash -lc '
export lightx2v_path=/workspace/LightX2V
export model_path="${MODEL_PATH}"
source /workspace/LightX2V/scripts/base/base.sh
python -m lightx2v.infer \
  --model_cls z_image \
  --task t2i \
  --model_path "${MODEL_PATH}" \
  --config_json "${CONFIG_JSON}" \
  --prompt "${PROMPT}" \
  --negative_prompt "${NEGATIVE_PROMPT}" \
  --save_result_path "${OUTPUT_PATH}" \
  --seed "${SEED}" \
  --aspect_ratio "${ASPECT_RATIO}"
'
