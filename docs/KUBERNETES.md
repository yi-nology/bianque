# Kubernetes 部署

chart 位于 [`helm/bianque`](../helm/bianque)，单副本形态：

```
Ingress（可选）
   ├── / ──> Service <release>-bianque-web :8080（openresty 静态站 + /api 反代）
   │              └──> Service <release>-bianque :8900
   └── /api、/healthz、/readyz ──> 同上反代

Deployment <release>-bianque       1 replica  Recreate
   ├── ConfigMap <release>-bianque-config   config-helm.yaml
   ├── Secret    <release>-bianque-secret   OPENAI_API_KEY / BQ_CREDENTIAL_KEY / BQ_JWT_SECRET / ...
   ├── PVC       <release>-bianque-data     /app/data
   ├── emptyDir / PVC / ConfigMap           /app/experts
   └── emptyDir / PVC                       /app/knowledge
```

## 前置

| 项 | 要求 |
|---|---|
| Kubernetes | 1.25+（K3s 均可） |
| Helm | 3.12+（本仓在 Helm 4 验证） |
| StorageClass | 默认可用；或显式 `storage.storageClass` |
| 镜像仓库 | 能拉 `ghcr.io/yi-nology/*`；私有网络见 [OFFLINE.md](OFFLINE.md) |

## 安装

```bash
helm install bianque ./helm/bianque -n bianque --create-namespace \
  --set bianque.openaiApiKey='sk-...'
```

默认值 = SQLite standalone + 前端容器 + 5Gi data PVC。不配 key 时 mock 模式。

## 访问

无 Ingress：

```bash
kubectl -n bianque port-forward svc/bianque-bianque-web 8080:8080
```

NodePort：

```bash
helm upgrade bianque ./helm/bianque -n bianque --reuse-values \
  --set frontend.service.type=NodePort \
  --set frontend.service.nodePort=30080
```

Ingress：

```bash
helm upgrade bianque ./helm/bianque -n bianque --reuse-values \
  --set ingress.enabled=true \
  --set ingress.className=nginx \
  --set ingress.host=bianque.example.com \
  --set ingress.tlsSecret=bianque-tls
```

## 配置

三种方式（优先级从低到高）：

1. chart 默认 `bianque.config`（standalone 示例）；
2. `--set-file bianque.config=my-config.yaml`（完整配置，推荐生产）；
3. `--set bianque.openaiApiKey=...` 等独立键（覆盖 Secret）。

生产配置模板：[`compose/config/config-prod.yaml.example`](../compose/config/config-prod.yaml.example)。
关键改动：

```yaml
storage:
  mode: postgres
  postgres:
    dsn: "postgres://bianque:<password>@<pg-host>:5432/bianque?sslmode=disable"
redis:
  addr: "<redis-host>:6379"
auth:
  jwt_secret: "<openssl rand -hex 32>"   # cluster 形态必填
```

敏感值走 Secret，不要写进 `bianque.config`：

```bash
--set bianque.openaiApiKey='sk-...'
--set bianque.credentialKey="$(openssl rand -hex 32)"
--set bianque.jwtSecret="$(openssl rand -hex 32)"
# 任意额外敏感环境变量：
--set bianque.extraEnvSecretKeys.BQ_ADMIN_PASSWORD='<口令>'
```

## 存储

| 挂载 | 默认 | 生产建议 |
|---|---|---|
| `/app/data` | PVC `<release>-bianque-data` | 必须保留；SQLite/凭证/附件 |
| `/app/experts` | emptyDir | 预灌包：`experts.existingClaim` 或 `experts.configMap` |
| `/app/knowledge` | emptyDir | `knowledge.persistence.enabled=true`（否则 Pod 重建清空） |

`storage.existingClaim` 可复用已有 PVC（RWX 仅 cluster 形态有意义）。

## 探针与滚动

- liveness `/healthz`（零依赖）、readiness `/readyz`（DB ping）
- 配置/Secret 变更通过 `checksum/*` 注解触发滚动
- `strategy: Recreate`：升级有停机窗口；多副本需外部 PG/Redis 并单独评估

## 升级 / 回滚

```bash
helm upgrade bianque ./helm/bianque -n bianque --reuse-values \
  --set image.tag=0.2.1 --set frontend.image.tag=0.2.1

helm history bianque -n bianque
helm rollback bianque 1 -n bianque
```

`--reuse-values` 不会读取 chart 新默认值：`bianque.config` 以用户值存在时，chart
默认配置的改动不会生效，需要显式更新用户值。

## 卸载

```bash
helm uninstall bianque -n bianque
# PVC 默认保留（数据安全）；确认后手工删除：
kubectl -n bianque delete pvc bianque-bianque-data
```

## 本地校验

```bash
helm lint helm/bianque
helm template bianque helm/bianque --set bianque.openaiApiKey=sk-test >/dev/null
helm template bianque helm/bianque --set bianque.openaiApiKey=sk-test \
  --set frontend.enabled=false >/dev/null
```