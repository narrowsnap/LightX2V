# Z-Image 文生图 OpenAI 兼容接口 Docker 部署

## 目标

在宿主机上以 Docker 常驻方式启动 `Z-Image` 文生图服务，并通过内网 IP 对外提供 OpenAI 兼容接口。

接口路径：

- `POST /v1/images/generations`
- `GET /v1/service/status`
- `GET /v1/files/download/{path}`

说明：

- 服务启动后会先开放 HTTP 接口，再在后台加载 `Z-Image` 模型。
- 模型加载期间，`/v1/service/status` 可访问，但提交生成任务会返回 `503`。

## 默认配置

- 模型目录宿主机路径：`/mnt/data/users/zhouyang/animate`
- 容器内模型路径：`/workspace/models/Z-Image`
- 服务端口：`8000`
- 服务监听：`0.0.0.0`
- 宿主机发布地址：`0.0.0.0:8000`
- 容器名：`lightx2v-zimage-openai`

## 启动

```bash
cd /home/withai/zhouyang/animate/LightX2V
bash scripts/server/start_server_z_image_openai_docker.sh
```

默认行为：

- 后台启动
- 容器固定命名
- 自动重启
- 如果已存在同名容器，先删除再重建

## 常用环境变量

```bash
PORT=8000 \
PUBLISH_HOST=0.0.0.0 \
HOST=0.0.0.0 \
CONTAINER_NAME=lightx2v-zimage-openai \
PUBLIC_BASE_URL=http://10.10.103.19:8000 \
bash scripts/server/start_server_z_image_openai_docker.sh
```

说明：

- `PUBLISH_HOST`：控制 Docker 端口发布到宿主机的哪个地址。对内网开放时应使用 `0.0.0.0`。
- `HOST`：控制容器内 FastAPI 监听地址。应保持 `0.0.0.0`。
- `PUBLIC_BASE_URL`：返回图片下载 URL 时使用的公网或内网基地址。若不设置，会按请求自动推断。
- `DETACH=0`：前台运行，便于排查日志。
- `EXTRA_DOCKER_ARGS`：透传额外的 `docker run` 参数。

## 验证

本机验证：

```bash
curl http://127.0.0.1:8000/v1/service/status
```

内网验证：

```bash
curl http://10.10.103.19:8000/v1/service/status
```

OpenAI 兼容接口示例：

```bash
curl -X POST http://10.10.103.19:8000/v1/images/generations \
  -H 'Content-Type: application/json' \
  -d '{
    "model": "z-image",
    "prompt": "一只站在窗边的橘猫，清晨阳光，电影感",
    "size": "1024x1024",
    "response_format": "url",
    "timeout_seconds": 600
  }'
```

## 排查

查看容器：

```bash
docker ps | grep lightx2v-zimage-openai
```

查看日志：

```bash
docker logs -f lightx2v-zimage-openai
```

如果本机可访问、其他机器不可访问，优先检查：

1. 宿主机安全组或防火墙是否放行 `8000/tcp`
2. 是否绑定成了 `127.0.0.1:8000:8000`
3. 访问方与宿主机是否处于同一内网
