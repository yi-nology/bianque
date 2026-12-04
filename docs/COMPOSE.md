# Compose 运维手册

安装与参数见 [../compose/README.md](../compose/README.md)。本文只讲日常运维。

## 服务与端口

| 服务 | 端口 | 健康检查 |
|---|---|---|
| `frontend` | `${WEB_PORT:-8080}` → 8080 | `/healthz-front` |
| `bianque` | `${BQ_PORT:-8900}` → 8900 | `/readyz` |
| `postgres` | 仅容器网络 | `pg_isready` |
| `redis` | 仅容器网络 | `redis-cli ping` |
| `nats` | 仅容器网络 | — |
| `milvus`（profile） | `127.0.0.1:19530` / `9091` | `/healthz` |

## 常用命令

```bash
docker compose ps
docker compose logs -f --tail 100 bianque
docker compose exec bianque sh          # 进后端容器（/app/bin/bianque-tools 在 PATH）
docker compose exec postgres psql -U bianque bianque
docker compose restart bianque          # 改 config 后
docker compose up -d                    # 应用 .env / compose 变更
```

## 配置生效

- `etc/config-prod.yaml` 修改后：`docker compose restart bianque`
- `.env` 修改后：`docker compose up -d`（重建容器）
- 初始管理员只在**空库首启**时创建；改 `BQ_ADMIN_PASSWORD` 对已有库不生效，请用控制台改密

## 备份

```bash
# PostgreSQL
docker compose exec -T postgres pg_dump -U bianque bianque | gzip > backup-$(date +%F).sql.gz

# 凭证密钥与配置（关键！丢了凭证密钥=凭证全废）
tar -czf data-etc-$(date +%F).tgz data/ etc/

# 知识库
tar -czf knowledge-$(date +%F).tgz knowledge/
```

## 重置

```bash
docker compose down -v                 # 删除 PG/Redis/NATS 卷
rm -rf data/ etc/config-prod.yaml     # 删除 SQLite/凭证/配置
# experts/ knowledge/ 按需保留
```

## 资源与限制

- 后端不设 CPU/内存上限（按需在 compose 加 `deploy.resources` / `mem_limit`）
- 日志：容器 stdout；长期保留请接外部日志驱动
- 单机形态 = 单副本；不要对 `bianque` 做 `--scale`（SQLite/单写语义、端口冲突）

## 故障排查

| 检查 | 命令 |
|---|---|
| 后端就绪 | `curl -sS localhost:8900/readyz` |
| 后端深检（含工具面） | `curl -sS localhost:8900/health` |
| 前端探针 | `curl -sS localhost:8080/healthz-front` |
| 容器状态 | `docker compose ps` |
| 依赖连通 | `docker compose exec bianque wget -qO- http://postgres:5432`（预期失败但能解析） |
| 端口占用 | `lsof -i :8080 -i :8900` |