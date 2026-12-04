# 离线 / 内网部署

两种做法：**离线导入镜像**（推荐）或**内网镜像仓库**。

## 镜像清单

| 镜像 | 必需 | 默认 tag |
|---|---|---|
| `ghcr.io/yi-nology/bianque-service` | 是 | `0.2.0`（见 `versions.env`） |
| `ghcr.io/yi-nology/bianque-frontend` | 是 | 同上 |
| `postgres` | compose 内置 PG | `16-alpine` |
| `redis` | 是 | `7-alpine` |
| `nats` | 可选（事件外发） | `2-alpine` |
| `milvusdb/milvus` | 可选（profile milvus） | `v2.4.15` |

## 做法 A：离线导入镜像

在能联网的机器上：

```bash
TAG=0.2.0
docker pull ghcr.io/yi-nology/bianque-service:${TAG}
docker pull ghcr.io/yi-nology/bianque-frontend:${TAG}
docker pull postgres:16-alpine
docker pull redis:7-alpine
docker pull nats:2-alpine

docker save -o bianque-images.tar \
  ghcr.io/yi-nology/bianque-service:${TAG} \
  ghcr.io/yi-nology/bianque-frontend:${TAG} \
  postgres:16-alpine redis:7-alpine nats:2-alpine
```

把 `bianque-images.tar` 与本仓拷到目标机：

```bash
docker load -i bianque-images.tar
docker images | grep -E 'bianque|postgres|redis|nats'
```

K3s（containerd）导入：

```bash
sudo k3s ctr -n k8s.io images import bianque-images.tar
# 或：sudo ctr -n k8s.io images import bianque-images.tar
```

然后正常 `scripts/install.sh` / `helm install`。compose 会优先用本地已有镜像；
`docker compose pull` 失败可忽略（`install.sh` 已做容错）。

## 做法 B：内网镜像仓库

把镜像 retag 推到内网 registry：

```bash
REG=registry.internal:5000/bianque
docker tag ghcr.io/yi-nology/bianque-service:0.2.0 ${REG}/bianque-service:0.2.0
docker tag ghcr.io/yi-nology/bianque-frontend:0.2.0 ${REG}/bianque-frontend:0.2.0
docker push ${REG}/bianque-service:0.2.0
docker push ${REG}/bianque-frontend:0.2.0
```

Compose（`compose/.env`）：

```ini
BIANQUE_IMAGE=registry.internal:5000/bianque/bianque-service
BIANQUE_FRONTEND_IMAGE=registry.internal:5000/bianque/bianque-frontend
BIANQUE_TAG=0.2.0
POSTGRES_IMAGE=registry.internal:5000/library/postgres:16-alpine
REDIS_IMAGE=registry.internal:5000/library/redis:7-alpine
NATS_IMAGE=registry.internal:5000/library/nats:2-alpine
```

Helm：

```bash
./scripts/deploy-k8s.sh \
  --set image.repository=registry.internal:5000/bianque/bianque-service \
  --set frontend.image.repository=registry.internal:5000/bianque/bianque-frontend
```

私有仓库认证：

```bash
kubectl -n bianque create secret docker-registry regcred \
  --docker-server=registry.internal:5000 \
  --docker-username=<user> --docker-password=<pass>
# values: imagePullSecrets: [{name: regcred}]
```

## 从源码构建（受限网络）

`compose/docker-compose.build.yml` 会从两个源仓构建：

- 后端：`golang:1.27-alpine` + `GOPROXY=https://goproxy.cn,direct`（源码内已钉）
- 前端：`node:22-alpine` + pnpm（`.npmrc` 指向 npmmirror）

仍需要能访问这些镜像与代理；完全断网请在联网机器构建后 `docker save` 导入。

## 校验

```bash
# compose 配置解析（不需要 daemon）
POSTGRES_PASSWORD=x docker compose -f compose/docker-compose.yml config -q

# 镜像是否齐全
docker images --format '{{.Repository}}:{{.Tag}}' | grep -E 'bianque|postgres|redis|nats'

# 启动后冒烟
scripts/smoke.sh
```