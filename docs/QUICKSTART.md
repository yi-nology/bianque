# 快速开始（10 分钟）

两条路：单机 Docker Compose，或 Kubernetes Helm。任选其一。

---

## A. Docker Compose（单机）

### 1. 准备

- Docker 24+（含 Compose v2）
- 2C4G 起步
- 一个 OpenAI 兼容端点的 API key（不配也能起，但诊断证据是占位内容）

### 2. 启动

```bash
git clone https://github.com/yi-nology/bianque.git
cd bianque
./scripts/install.sh
```

脚本会：

1. 生成 `.env` 与随机密钥（数据库口令 / 凭证主密钥 / JWT / 审批 / 告警 / 管理员）；
2. 渲染 `compose/etc/config-prod.yaml`；
3. 拉起 PostgreSQL + Redis + NATS + 后端 + 前端；
4. 等 `/readyz` 与前端探针通过，跑冒烟，打印入口与管理员口令。

### 3. 登录

浏览器打开 <http://127.0.0.1:8080>：

- 用户名 `admin`
- 口令 = 安装脚本输出的 `管理员: admin / <口令>`（也写在 `compose/.env` 的
  `BQ_ADMIN_PASSWORD`）

首次登录后到「设置 → 账号」改密。

### 4. 配 LLM（可选，推荐）

编辑 `compose/.env`：

```ini
OPENAI_API_KEY=sk-...
```

重启后端：

```bash
cd compose && docker compose up -d bianque
```

或直接在控制台「设置 → 模型」里配置。

### 5. 下一步

- 给目标机加 SSH 凭证：「凭证」页
- 在「专家」页看已装配的领域包
- 新建会话，问一个真实故障（如「服务器负载很高，帮我查一下」）

---

## B. Kubernetes（Helm）

### 1. 准备

- K8s 1.25+ / K3s
- Helm 3.12+
- 默认 StorageClass（backend 的 `/app/data` PVC 要用）
- 能拉 GHCR 镜像（离线见 [OFFLINE.md](OFFLINE.md)）

### 2. 安装（默认 SQLite + 前端）

```bash
git clone https://github.com/yi-nology/bianque.git
cd bianque

helm install bianque ./helm/bianque \
  --namespace bianque --create-namespace \
  --set bianque.openaiApiKey='sk-...'
```

### 3. 访问

```bash
kubectl -n bianque port-forward svc/bianque-bianque-web 8080:8080
# 浏览器 http://127.0.0.1:8080
```

生产入口用 Ingress：

```bash
helm upgrade bianque ./helm/bianque -n bianque --reuse-values \
  --set ingress.enabled=true \
  --set ingress.className=nginx \
  --set ingress.host=bianque.example.com
```

### 4. 管理员口令

未显式设置时，启动日志打印一次性随机口令：

```bash
kubectl -n bianque logs deploy/bianque-bianque | grep -i admin
```

也可在安装时注入：

```bash
--set bianque.extraEnvSecretKeys.BQ_ADMIN_PASSWORD='<口令>'
```

### 5. 用外部 PostgreSQL（生产）

参考 [`compose/config/config-prod.yaml.example`](../compose/config/config-prod.yaml.example)
准备一份完整配置，把 `storage.postgres.dsn` 与 `redis.addr` 改成集群内可达地址，
然后：

```bash
./scripts/deploy-k8s.sh \
  --namespace bianque --release bianque \
  --config my-config.yaml \
  --set bianque.openaiApiKey='sk-...'
```

或：

```bash
helm upgrade --install bianque ./helm/bianque -n bianque \
  --set-file bianque.config=my-config.yaml \
  --set bianque.openaiApiKey='sk-...'
```

---

## 常见问题

| 现象 | 处理 |
|---|---|
| 控制台能打开但诊断全是「工具不可用」 | 检查后端 `BQ_TOOLS_BIN`（compose 镜像已内置 `/app/bin/bianque-tools`）；看 `docker compose logs bianque` |
| 登录后立即 401 | 前后端时区/时钟不一致，或反代丢失 Cookie；确认宿主机 NTP |
| `readyz` 一直不通过 | 数据库/Redis 未就绪：`docker compose ps` 看 healthcheck |
| K8s Pod Pending | 没有默认 StorageClass；指定 `storage.storageClass` 或关掉 PVC 需求 |
| 镜像拉取失败 | 离线环境按 [OFFLINE.md](OFFLINE.md) 导入镜像 |