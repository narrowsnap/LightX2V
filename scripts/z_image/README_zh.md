# Z-Image 在 Docker 中使用

## 结论

截至 `2026-04-03`，当前机器的 Docker 环境支持运行 `LightX2V` 版的 `Z-Image-Turbo`：

- 宿主机已安装 `Docker 25.0.1` 与 `Docker Compose v2.24.2`
- `docker info` 中存在 `nvidia` runtime
- 已实测 `docker run --gpus all nvidia/cuda:12.8.0-runtime-ubuntu22.04 nvidia-smi` 成功
- 已实测 `lightx2v/lightx2v:26011201-cu128` 容器内 `torch.cuda.is_available()` 为 `True`
- 已实测当前仓库挂载进容器后，可正常导入 `lightx2v` 与 `ZImageRunner`

因此，**Docker 本身支持**；真正决定能否顺利出图的关键是：

- 是否能下载 `Tongyi-MAI/Z-Image-Turbo` 与量化权重
- 显存是否足够
- Attention 后端是否与当前 GPU 匹配

另外，当前机器上还存在本地原始模型目录：

- `/mnt/data/users/zhouyang/animate/Z-Image`

我已经补了一个默认使用这个本地目录的 Docker 入口，适合直接跑原始 `Z-Image`。

## 当前仓库支持范围

当前 `LightX2V` 仓库里已经内置了 `Z-Image-Turbo` 的接入，入口包括：

- `scripts/z_image/z_image_turbo_t2i.sh`
- `examples/z-image-turbo/z_image_turbo.py`
- `configs/z_image/*.json`

注意：

- 当前仓库现成脚本和界面入口针对的是 `Z-Image-Turbo` 文生图
- 当前仓库的 `z_image` runner 也能直接读取原始 `Z-Image` 目录结构
- 我检查了 `Tongyi-MAI/Z-Image` 官方仓库，仓库中没有 `Dockerfile` 或 `docker-compose` 文件；这里的 Docker 支持来自 `LightX2V` 镜像，而不是 `Z-Image` 官方仓库直接提供的容器方案

## 为什么默认用 `torch_sdpa`

仓库自带的 `Z-Image` 配置默认写的是 `flash_attn3`。当前机器的 GPU 是 `RTX A5000`，计算能力为 `sm_86`。为了降低 attention 后端兼容性风险，这里新增了：

- `configs/z_image/z_image_turbo_t2i_offload_torch_sdpa.json`

这个配置保留了：

- `cpu_offload`
- `Qwen3 int4`
- `DiT FP8`

同时把 attention 改成了更稳妥的 `torch_sdpa`，更适合这台机器先跑通。

## 使用本地原始 Z-Image 模型

如果你要直接使用宿主机上的原始模型目录：

- `/mnt/data/users/zhouyang/animate/Z-Image`

执行：

```bash
bash scripts/z_image/z_image_t2i_local_docker.sh
```

默认行为：

- 容器镜像：`lightx2v/lightx2v:26011201-cu128`
- 宿主机模型根目录：`/mnt/data/users/zhouyang/animate`
- 容器内模型路径：`/workspace/models/Z-Image`
- 配置文件：`configs/z_image/z_image_t2i_offload_torch_sdpa.json`
- 输出图片：`save_results/z_image_local_docker.png`

这个入口对应的是原始 `Z-Image`，默认参数更接近官方推荐：

- `infer_steps=40`
- `guidance_scale=4.0`
- `enable_cfg=true`
- `cpu_offload=true`
- `attn_type=torch_sdpa`

## OpenAI 兼容图片接口

我已经给服务端补了一个最小可用的 OpenAI 兼容图片接口：

- `POST /v1/images/generations`

目前支持：

- `prompt`
- `model`
- `size`
- `response_format`
- `n`
- `negative_prompt`：这是 LightX2V 扩展字段
- `infer_steps`：这是 LightX2V 扩展字段
- `seed`：这是 LightX2V 扩展字段

当前限制：

- 只支持 `n=1`
- 当前只做了 `images/generations`
- `response_format` 支持 `url` 和 `b64_json`
- 实际底层仍然是当前服务启动时绑定的模型；如果你是用 `Z-Image` 启动服务，这个接口背后就是 `Z-Image`

启动方式：

```bash
bash scripts/server/start_server_z_image_openai_docker.sh
```

默认映射：

- 宿主机模型目录：`/mnt/data/users/zhouyang/animate`
- 容器内模型路径：`/workspace/models/Z-Image`
- 服务监听：`0.0.0.0:8000`
- 本机访问：`http://127.0.0.1:8000`
- 内网访问：`http://<服务器内网IP>:8000`

如果你希望接口返回的图片下载地址固定为某个内网地址，启动时显式传入：

```bash
PUBLIC_BASE_URL=http://<服务器内网IP>:8000 \
bash scripts/server/start_server_z_image_openai_docker.sh
```

这样 `response_format=url` 时返回的 `url` 会固定使用这个基地址，而不是根据请求头自动推断。

调用示例：

```bash
curl http://<服务器内网IP>:8000/v1/images/generations \
  -H 'Content-Type: application/json' \
  -d '{
    "model": "z-image",
    "prompt": "电影级人像摄影，两名年轻亚洲女性站在灰色背景前，真实皮肤质感，高级时尚杂志封面感",
    "size": "1024x1792",
    "response_format": "url",
    "infer_steps": 40,
    "negative_prompt": "低质量，模糊，畸形手部，多余手指"
  }'
```

如果你需要 `b64_json`：

```bash
curl http://<服务器内网IP>:8000/v1/images/generations \
  -H 'Content-Type: application/json' \
  -d '{
    "model": "z-image",
    "prompt": "一只站在月球上的橘猫，电影感，超高细节",
    "size": "1024x1024",
    "response_format": "b64_json"
  }'
```

## 直接运行

先确保本机已有镜像；当前机器已经有：

```bash
lightx2v/lightx2v:26011201-cu128
```

执行：

```bash
bash scripts/z_image/z_image_turbo_t2i_offload_docker.sh
```

默认行为：

- 容器镜像：`lightx2v/lightx2v:26011201-cu128`
- 模型路径：`Tongyi-MAI/Z-Image-Turbo`
- 配置文件：`configs/z_image/z_image_turbo_t2i_offload_torch_sdpa.json`
- 输出图片：`save_results/z_image_turbo_docker.png`
- Hugging Face 缓存目录：`${HOME}/.cache/huggingface`

## 常用覆盖方式

自定义 prompt：

```bash
PROMPT='一张带有中文招牌的赛博朋克街景，霓虹灯，电影感，超高细节' \
bash scripts/z_image/z_image_turbo_t2i_offload_docker.sh
```

指定输出路径：

```bash
OUTPUT_PATH=/workspace/LightX2V/save_results/my_z_image.png \
bash scripts/z_image/z_image_turbo_t2i_offload_docker.sh
```

如果你已经把模型下载到宿主机，可以额外挂载目录，再把 `MODEL_PATH` 指向容器内路径：

```bash
EXTRA_DOCKER_ARGS='-v /data/models:/workspace/models' \
MODEL_PATH=/workspace/models/Z-Image-Turbo \
bash scripts/z_image/z_image_turbo_t2i_offload_docker.sh
```

## 对这台机器的判断

这台机器是 `RTX A5000 24GB`。结合官方仓库对 `Z-Image-Turbo` 的说明，以及 `LightX2V` 提供的 `offload + FP8 + int4` 路线，可以给出比较稳妥的判断：

- **Docker 环境支持**
- **运行 `Z-Image-Turbo` 有较大概率可行**
- **优先使用当前新增的 offload 配置，而不是直接上默认 `flash_attn3` 配置**
- **原始 `Z-Image` 50 步模型比 Turbo 更重；在 `RTX A5000 24GB` 上建议先使用我新增的 `40 steps + cpu_offload + torch_sdpa` 配置**

## 相关链接

- 官方仓库：https://github.com/Tongyi-MAI/Z-Image
- Z-Image-Turbo 模型：https://huggingface.co/Tongyi-MAI/Z-Image-Turbo
- LightX2V Docker 镜像：https://hub.docker.com/r/lightx2v/lightx2v/tags
