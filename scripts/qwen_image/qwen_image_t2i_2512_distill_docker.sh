#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
image="lightx2v/lightx2v:26011201-cu128"
models_root="/mnt/data/users/zhouyang/animate"
model_path="/workspace/models/Qwen-Image-2512"
output_path="/workspace/LightX2V/save_results/qwen_image_t2i_2512_distill_test.png"
prompt="一只戴着宇航员头盔的橘猫，站在月球表面，电影感，高细节"

docker run --rm --gpus all --ipc=host \
  -v "${repo_root}:/workspace/LightX2V" \
  -v "${models_root}:/workspace/models" \
  "${image}" \
  bash -lc "
export lightx2v_path=/workspace/LightX2V
export model_path=${model_path}
source /workspace/LightX2V/scripts/base/base.sh
python -m lightx2v.infer \
  --model_cls qwen_image \
  --task t2i \
  --model_path \"\$model_path\" \
  --config_json /workspace/LightX2V/configs/qwen_image/qwen_image_t2i_2512_distill.json \
  --prompt \"${prompt}\" \
  --negative_prompt \" \" \
  --save_result_path ${output_path} \
  --seed 42
"
