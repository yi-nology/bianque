# Docker Compose 部署

单机形态：PostgreSQL + Redis + NATS + 后端 + 前端，一条命令拉起。

## 拓扑

```
浏览器 ──:8080──> frontend (openresty)
                     │  /api/*、/healthz、/readyz 反代（SSE 关缓冲）
                     ▼
                  bianque:8900 ──> postgres:5432
                     │           └> redis:6379
                     │           └> nats:4222（可选旁路）
                     └─ /app/etc /app/experts /app/knowledge /app/data（挂载）
```

## 前置

- Docker 24+，Compose v2；2C4G 起步，磁盘 ≥ 10GB
- amd64 / arm64 均可（镜像多架构）
- 能访问 GHCR；离线环境见 [../docs/OFFLINE.md](../docs/OFFLINE.md)

## 安装

```bash
../scripts/install.sh
```

脚本生成：

| 文件 | 内容 |
|---|---|
| `.env`（600） | 数据库口令、凭证主密钥、JWT/审批/告警密钥、初始管理员口令 |
| `etc/config-prod.yaml`（600） | 由 `config/config-prod.yaml.example` 渲染，占位符已替换 |
| `experts/ knowledge/ data/` | 运行时目录（首启自动落 seed） |

手工方式：

```bash
cp .env.example .env && chmod 600 .env
# 填 POSTGRES_PASSWORD（必填）、OPENAI_API_KEY（可选）、其余可留空
cp config/config-prod.yaml.example etc/config-prod.yaml
# 替换其中 <PLACEHOLDER_*> 占位符
docker compose up -d
```

## 环境变量（.env）

| 变量 | 必填 | 说明 |
|---|---|---|
| `POSTGRES_PASSWORD` | 是 | PostgreSQL 口令 |
| `OPENAI_API_KEY` | 否 | 不填 = mock 模式 |
| `BQ_CREDENTIAL_KEY` | 否 | 凭证主密钥；空 = 首启自动生成落盘 `data/credentials.key` |
| `BQ_ADMIN_PASSWORD` | 否 | 初始管理员口令；空 = 启动日志打印随机值 |
| `LLM_BASE_URL` / `LLM_MODEL` / `LLM_STRONG_MODEL` | 否 | 仅 `install.sh` 渲染配置时使用 |
| `BQ_PORT` / `WEB_PORT` / `BQ_EXTAPI_PORT` | 否 | 默认 8900 / 8080 / 8990 |
| `BIANQUE_IMAGE` / `BIANQUE_FRONTEND_IMAGE` / `BIANQUE_TAG` | 否 | 镜像与版本覆盖 |
| `POSTGRES_IMAGE` / `REDIS_IMAGE` / `NATS_IMAGE` / `MILVUS_IMAGE` | 否 | 依赖镜像覆盖（离线） |
| `TZ` | 否 | 默认 `Asia/Shanghai` |

## 卷与目录

命名卷：`pgdata`、`redisdata`、`natsdata`（`milvusdata` 仅 milvus profile）。

绑定挂载（相对本目录）：

| 宿主 | 容器 | 说明 |
|---|---|---|
| `etc/` | `/app/etc`（只读） | 配置 `config-prod.yaml` |
| `experts/` | `/app/experts`（可写） | 领域包；空目录时首启把内嵌 seed 落盘到这里（预灌包后可改回只读） |
| `knowledge/` | `/app/knowledge` | 知识库（飞轮可写） |
| `data/` | `/app/data` | SQLite/凭证密钥/工具运行时 |

## 可选 profiles

```bash
# Milvus 向量检索（基础设施预留；应用侧默认仍走本地 TF-IDF）
docker compose --profile milvus up -d
```

## 日常操作

```bash
docker compose ps
docker compose logs -f bianque
docker compose logs -f frontend
docker compose restart bianque
docker compose down            # 停止，保留数据
docker compose down -v && rm -rf etc/experts/knowledge/data   # 彻底重置（危险）
```

## 升级

```bash
# 改 ../versions.env 的 BIANQUE_VERSION，或：
BIANQUE_TAG=0.2.1 docker compose pull
BIANQUE_TAG=0.2.1 docker compose up -d
../scripts/smoke.sh
```

回滚 = 把 tag 改回上一版再 `up -d`；数据库自动迁移只向前，跨大版本回滚前先备份
（见 [../docs/UPGRADE_ROLLBACK.md](../docs/UPGRADE_ROLLBACK.md)）。

## 从源码构建

```bash
# 源仓与本仓同父目录
docker compose -f docker-compose.yml -f docker-compose.build.yml up -d --build
```

路径不同时用 `BQ_SERVICE_CONTEXT` / `BQ_FRONTEND_CONTEXT` /
`BQ_FRONTEND_DOCKERFILE` 覆盖（见 `docker-compose.build.yml` 头注）。