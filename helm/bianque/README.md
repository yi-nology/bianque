# bianque Helm Chart

扁鹊（Bianque）的 Kubernetes 部署 chart：后端 Deployment + 前端 Deployment（openresty
静态站 + `/api` 反代）+ `/app/data` PVC + 可选 Ingress。单副本形态（`strategy:
Recreate`）——SQLite 或外部 PostgreSQL 均可。

- 默认镜像：`ghcr.io/yi-nology/bianque-service` / `ghcr.io/yi-nology/bianque-frontend`
- 默认 tag：`.Chart.AppVersion`（与仓根 `versions.env` 同源）
- 默认配置：standalone（SQLite + 零外部依赖），不配 LLM key 时 mock 模式

## 安装

```bash
# 最小安装：SQLite + 前端，控制台走 port-forward
helm install bianque ./helm/bianque -n bianque --create-namespace \
  --set bianque.openaiApiKey='sk-...'

kubectl -n bianque port-forward svc/bianque-bianque-web 8080:8080
# → http://127.0.0.1:8080
```

生产（PostgreSQL + Redis + 完整配置）：

```bash
helm install bianque ./helm/bianque -n bianque --create-namespace \
  --set-file bianque.config=my-config.yaml \
  --set bianque.openaiApiKey='sk-...' \
  --set bianque.credentialKey="$(openssl rand -hex 32)"
```

`my-config.yaml` 可用 [`../../compose/config/config-prod.yaml.example`](../../compose/config/config-prod.yaml.example)
作起点（把 `postgres`/`redis` 地址改成集群内可达地址）。

## 常用 values

| Key | 默认 | 说明 |
|---|---|---|
| `image.repository` / `image.tag` | GHCR / AppVersion | 后端镜像 |
| `frontend.enabled` | `true` | 是否部署前端容器 |
| `frontend.image.repository` / `tag` | GHCR / AppVersion | 前端镜像 |
| `frontend.service.type` / `nodePort` | ClusterIP / null | 无 Ingress 时可 NodePort 直开 |
| `ingress.enabled` / `host` / `tlsSecret` | false / example / 空 | Ingress 主入口指向前端 |
| `bianque.config` | standalone 示例 | 完整应用配置（`--set-file`） |
| `bianque.openaiApiKey` | 空 | LLM key（进 Secret）；空 = mock |
| `bianque.credentialKey` | 空 | 凭证主密钥；单副本可留空（首启自动生成） |
| `bianque.jwtSecret` | 空 | 覆盖 `auth.jwt_secret`（cluster 形态应显式设置） |
| `storage.size` / `storageClass` | 5Gi / 默认 | `/app/data` PVC |
| `knowledge.persistence.enabled` | false | 开知识库 PVC（否则 emptyDir，Pod 重建清空） |
| `extapi.enabled` / `port` / `token` | false / 8990 / 空 | 外部接入面 |
| `imagePullSecrets` | `[]` | 私有 registry |

## 存储

| 挂载 | 默认 | 生产建议 |
|---|---|---|
| `/app/data` | PVC `<fullname>-data` | 必留；SQLite/凭证/附件都在这里 |
| `/app/experts` | emptyDir（首启 seed 落盘） | 预灌包时用 `experts.existingClaim` / `experts.configMap` |
| `/app/knowledge` | emptyDir | 开 `knowledge.persistence.enabled=true` |

多副本：chart 是单副本 `Recreate` 语义。多副本需外部 PostgreSQL + Redis 并按
`bianque-service` 的 cluster 模式单独评估（本 chart 不提供选主/迁移编排）。

## 升级 / 回滚

```bash
helm upgrade bianque ./helm/bianque -n bianque --reuse-values \
  --set image.tag=0.2.1 --set frontend.image.tag=0.2.1
helm rollback bianque -n bianque
```

注意：`--reuse-values` 不会读取 chart 新默认值；`bianque.config` 以用户值存在时，
chart 默认配置的改动不会生效，需显式更新用户值。

## 本地渲染校验

```bash
helm lint helm/bianque
helm template bianque helm/bianque >/dev/null
helm template bianque helm/bianque --set bianque.openaiApiKey=sk-test --set frontend.enabled=false >/dev/null
```