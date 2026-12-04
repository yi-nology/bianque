# 升级与回滚

## 版本模型

- [`versions.env`](../versions.env)：`BIANQUE_VERSION` = 镜像 tag = chart appVersion；
  两个源仓的构建 commit 也钉在这里。
- 发布：推 `v*` tag → release workflow 从钉定 commit 构建双镜像推 GHCR，并打包 chart。
- 升级 = 改版本 → 拉新镜像 / `helm upgrade`。

## 升级前检查

1. 备份数据库（见下）；
2. 确认新版本镜像已可拉取（`docker pull` / `skopeo inspect`）；
3. 在测试环境先跑一遍 [`smoke.sh`](../scripts/smoke.sh)；
4. 平台启动时会自动迁移表结构（AutoMigrate）：**迁移只向前**，回滚代码不等于回滚
   表结构。

## Docker Compose

### 升级

```bash
cd compose
# 方式一：改 ../versions.env 的 BIANQUE_VERSION
# 方式二：显式指定
BIANQUE_TAG=0.2.1 docker compose pull
BIANQUE_TAG=0.2.1 docker compose up -d
../scripts/smoke.sh
```

`docker compose up -d` 只重建镜像有变化的容器；PostgreSQL/Redis 不动。

### 回滚

```bash
BIANQUE_TAG=0.2.0 docker compose pull
BIANQUE_TAG=0.2.0 docker compose up -d
```

若新版本已跑过数据库迁移且旧版本不兼容，需要**恢复备份**：

```bash
# 备份（升级前）
docker compose exec -T postgres pg_dump -U bianque bianque | gzip > bianque-$(date +%F).sql.gz

# 恢复（回滚时）
gunzip -c bianque-2026-12-04.sql.gz | docker compose exec -T postgres psql -U bianque bianque
```

同时备份 `compose/data/`（凭证密钥）与 `compose/etc/`（配置）。

## Kubernetes / Helm

### 升级

```bash
helm upgrade bianque ./helm/bianque -n bianque --reuse-values \
  --set image.tag=0.2.1 \
  --set frontend.image.tag=0.2.1 \
  --wait --timeout 10m

kubectl -n bianque rollout status deploy/bianque-bianque
kubectl -n bianque rollout status deploy/bianque-bianque-web
```

或用脚本：

```bash
./scripts/deploy-k8s.sh --tag 0.2.1 --smoke
```

### 回滚

```bash
helm history bianque -n bianque
helm rollback bianque <revision> -n bianque --wait
kubectl -n bianque rollout status deploy/bianque-bianque
```

数据库回滚同 compose：从备份恢复 PostgreSQL / `/app/data` PVC。

### 备份

```bash
# 外部 PostgreSQL
pg_dump -h <host> -U bianque bianque | gzip > bianque-$(date +%F).sql.gz

# chart 内 SQLite（默认 standalone）
kubectl -n bianque exec deploy/bianque-bianque -- \
  cat /app/data/bianque.db > bianque.db.bak

# data 卷整体（含凭证密钥）
kubectl -n bianque cp <pod>:/app/data ./data-backup
```

## 注意

- `--reuse-values` 不会读取 chart 新默认值：`bianque.config` 以用户值存在时，
  chart 默认配置的改动不会生效。
- 前后端版本可以独立升级（镜像解耦），但建议成对升级，避免契约漂移。
- `strategy: Recreate`：升级期间后端有停机窗口；需要零停机请评估多副本 + 外部
  PG/Redis 的 cluster 形态（本 chart 不提供编排）。