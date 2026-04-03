#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
image="${IMAGE:-lightx2v/lightx2v:26011201-cu128}"
hf_cache="${HF_CACHE:-${HOME}/.cache/huggingface}"
model_path="${MODEL_PATH:-Tongyi-MAI/Z-Image-Turbo}"
config_json="${CONFIG_JSON:-/workspace/LightX2V/configs/z_image/z_image_turbo_t2i_offload_torch_sdpa.json}"
output_path="${OUTPUT_PATH:-/workspace/LightX2V/save_results/z_image_turbo_docker.png}"
prompt="${PROMPT:-一张电影感海报：一只戴着透明宇航员头盔的橘猫站在月球表面，背后是蓝色星云与遥远地球，画面包含清晰中文霓虹字“通义造相”，超高细节，真实光影。}"
negative_prompt="${NEGATIVE_PROMPT:- }"
seed="${SEED:-42}"
aspect_ratio="${ASPECT_RATIO:-16:9}"
extra_docker_args="${EXTRA_DOCKER_ARGS:-}"

mkdir -p "${hf_cache}" "${repo_root}/save_results"

docker run --rm --gpus all --ipc=host \
  -e HF_HOME=/root/.cache/huggingface \
  -e HF_HUB_CACHE=/root/.cache/huggingface/hub \
  -e MODEL_PATH="${model_path}" \
  -e CONFIG_JSON="${config_json}" \
  -e OUTPUT_PATH="${output_path}" \
  -e PROMPT="${prompt}" \
  -e NEGATIVE_PROMPT="${negative_prompt}" \
  -e SEED="${seed}" \
  -e ASPECT_RATIO="${aspect_ratio}" \
  -v "${repo_root}:/workspace/LightX2V" \
  -v "${hf_cache}:/root/.cache/huggingface" \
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
