# 配置与密钥

配置分三层：**环境变量**（部署形态）→ **config yaml**（平台行为）→ **控制台运行时**
（页面里改的设置）。本文覆盖前两层。

## 1. 环境变量（部署层）

### Compose（`compose/.env`）

| 变量 | 作用 |
|---|---|
| `POSTGRES_PASSWORD` | PostgreSQL 口令（必填） |
| `OPENAI_API_KEY` | LLM key；空 = mock 模式 |
| `BQ_CREDENTIAL_KEY` | 凭证平面主密钥（hex 32 字节）；空 = 首启自动生成 `data/credentials.key` |
| `BQ_ADMIN_PASSWORD` | 初始管理员口令；空 = 启动日志打印随机值 |
| `BQ_PORT` / `WEB_PORT` / `BQ_EXTAPI_PORT` | 宿主端口 |
| `BIANQUE_TAG` / `BIANQUE_IMAGE` / `BIANQUE_FRONTEND_IMAGE` | 镜像覆盖 |
| `POSTGRES_IMAGE` / `REDIS_IMAGE` / `NATS_IMAGE` / `MILVUS_IMAGE` | 依赖镜像覆盖 |
| `TZ` | 时区 |

### Helm（values → Secret/ConfigMap）

| values key | 环境变量 |
|---|---|
| `bianque.openaiApiKey` | `OPENAI_API_KEY` |
| `bianque.credentialKey` | `BQ_CREDENTIAL_KEY` |
| `bianque.jwtSecret` | `BQ_JWT_SECRET` |
| `bianque.extraEnvSecretKeys.<NAME>` | `<NAME>`（任意敏感变量） |
| `extraEnv.<NAME>` | `<NAME>`（非敏感） |

## 2. 配置文件（平台行为）

- Compose：`compose/etc/config-prod.yaml`（`install.sh` 从模板渲染）
- Helm：`--set-file bianque.config=<file>`（文件名在 Pod 内为 `config-<env>.yaml`）

最小可用配置（standalone，零外部依赖）：

```yaml
mode: standalone
server:
  host: 0.0.0.0
  port: 8900
storage:
  mode: sqlite
  sqlite:
    path: data/bianque.db
experts:
  dir: ./experts
llm:
  base_url: https://api.openai.com/v1
  api_key_env: OPENAI_API_KEY
  model: gpt-4o-mini
  strong_model: gpt-4o
```

生产（cluster，PostgreSQL + Redis）见
[`compose/config/config-prod.yaml.example`](../compose/config/config-prod.yaml.example)。

### 关键段

| 段 | 说明 |
|---|---|
| `storage` | `sqlite`（单副本）或 `postgres`（cluster）；`pool` 控制连接预算 |
| `redis` | cluster 形态必配；standalone 可省略 |
| `nats` | 事件外发旁路；不配 = 零开销 |
| `llm` | OpenAI 兼容端点；`api_key_env` 指向环境变量名 |
| `auth` | `jwt_secret`（cluster 必填）、`token_ttl`；管理员口令走 `BQ_ADMIN_PASSWORD` |
| `approval` | 审批超时（默认 deny）、`secret`（执行凭据 HMAC） |
| `mcp.servers` | 工具面：`/app/bin/bianque-tools` 随镜像内置 |
| `knowledge` / `experts` | 挂载目录 |
| `verdict_judge` | 结论合议层 |
| `otel` | OpenTelemetry 导出（空 = noop） |

## 3. 密钥生成

```bash
openssl rand -hex 32   # BQ_CREDENTIAL_KEY / JWT_SECRET / APPROVAL_SECRET
openssl rand -hex 24   # ALERT_TOKEN / 数据库口令
```

`install.sh` 会自动生成并写入 `.env`（600）与 `etc/config-prod.yaml`（600）。

## 4. 初始管理员

- `BQ_ADMIN_PASSWORD` 有值 → 用该口令
- 为空 → 启动日志打印一次性随机口令：

```bash
docker compose logs bianque | grep -i admin
kubectl -n bianque logs deploy/bianque-bianque | grep -i admin
```

登录后立即改密（设置 → 账号）。

## 5. LLM 端点

任意 OpenAI 兼容端点：

```yaml
llm:
  base_url: https://<endpoint>/v1
  api_key_env: OPENAI_API_KEY
  model: <fast-model>
  strong_model: <strong-model>
  # 可选限流/计价
  # call_concurrency: 3
  # rpm_limit: 10
  # pricing:
  #   <model>: { input_per_m: 0.30, output_per_m: 1.20 }
```

不配 key 时平台以 mock 模式启动：界面可用，诊断证据为占位内容。

## 6. 外部接入面（extapi）

独立端口（默认 8990）的工作流 REST/SSE + 可嵌入挂件，缺省关闭。

Compose（`compose/.env`）：

```ini
BQ_EXT_API_ENABLED=true
BQ_EXT_API_TOKEN=<openssl rand -hex 24>
# BQ_EXT_API_ALLOWED_ORIGINS=https://your-site.example.com
```

Helm：

```bash
--set extapi.enabled=true --set extapi.token="$(openssl rand -hex 24)"
```

前端会把 `/extapi/` 前缀剥离后反代到该端口。