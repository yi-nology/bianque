# bianque · 部署

[![ci](https://github.com/yi-nology/bianque/actions/workflows/ci.yml/badge.svg)](https://github.com/yi-nology/bianque/actions/workflows/ci.yml)
[![release](https://github.com/yi-nology/bianque/actions/workflows/release.yml/badge.svg)](https://github.com/yi-nology/bianque/releases)

[扁鹊 智能（Bianque）](https://github.com/yi-nology/bianque-service) 是将专业经验变成
Agent 可执行工作流的**多智能体协作平台**：内置运维（Linux 服务器 / Kubernetes）等场景，
也支持研发交付、产品数据等通用专业角色；专家 = 外置领域包，LLM 驱动「理解 → 分派角色 →
采集证据 → 审批 → 执行」，治理前置（审批闸门 / RBAC / 凭证四平面 / 审计哈希链）。

本仓是 **bianque 家族的部署唯一入口**，只放部署物，不放业务代码：

| 仓 | 职责 |
|---|---|
| **bianque**（本仓） | docker compose / Kubernetes 部署、镜像发布、部署文档 |
| [bianque-service](https://github.com/yi-nology/bianque-service) | Go 后端（编排引擎 / 治理面 / 工具面） |
| [bianque-frontend](https://github.com/yi-nology/bianque-frontend) | Web 控制台（React + Vite + antd） |
| [bianque-hub](https://github.com/yi-nology/bianque-hub) | 领域包内容资产（技能 / 专家 / 工作流） |

## 两种部署形态

| 形态 | 适用 | 入口 |
|---|---|---|
| **Docker Compose** | 单机 / 内网主机 / 快速试用 | [`compose/`](compose/README.md) |
| **Kubernetes（Helm）** | K8s / K3s 集群 | [`helm/bianque`](helm/bianque/README.md) |

两种形态跑的是同一组镜像：`ghcr.io/yi-nology/bianque-service` 与
`ghcr.io/yi-nology/bianque-frontend`（多架构 amd64/arm64，版本由
[`versions.env`](versions.env) 单源钉定）。

## 快速开始：Docker Compose

前置：Docker 24+（含 Compose v2），2C4G 起步；amd64 / arm64 均可。

```bash
git clone https://github.com/yi-nology/bianque.git
cd bianque
./scripts/install.sh
```

脚本会生成 `.env` 与配置（含随机数据库密码、JWT / 审批 / 告警密钥、管理员口令），
拉起 PostgreSQL + Redis + NATS + 后端 + 前端，等待就绪后打印入口：

- 控制台：<http://127.0.0.1:8080>
- 后端直连：<http://127.0.0.1:8900>（`/readyz` 就绪探针、`/health` 深检）

手工方式与参数说明见 [compose/README.md](compose/README.md) 与
[docs/CONFIGURATION.md](docs/CONFIGURATION.md)。

> 不配 `OPENAI_API_KEY` 时平台以 **mock 模式**启动：界面能点、流程能走，但诊断
> 证据全是占位内容。真实诊断需要任一 OpenAI 兼容端点的 key。

## 快速开始：Kubernetes

前置：K8s 1.25+ / K3s，Helm 3.12+（本仓在 Helm 4 上验证），有默认 StorageClass。

```bash
helm install bianque ./helm/bianque \
  --namespace bianque --create-namespace \
  --set bianque.openaiApiKey='sk-...'
```

默认渲染 **SQLite standalone**（零外部依赖）+ 前端。需要 PostgreSQL / Redis 时用
`--set-file bianque.config=...` 提供完整配置，示例见
[compose/config/config-prod.yaml.example](compose/config/config-prod.yaml.example)。

更完整的封装（values 叠加、config 文件、镜像 tag 覆盖、rollout 验收）：

```bash
./scripts/deploy-k8s.sh --namespace bianque --release bianque \
  --config my-config.yaml --set-file ...
```

详见 [docs/KUBERNETES.md](docs/KUBERNETES.md)。

## 从源码构建镜像

需要把两个源仓与本仓放在同一父目录：

```
work/
├── bianque/            # 本仓
├── bianque-service/
└── bianque-frontend/
```

```bash
docker compose -f compose/docker-compose.yml \
               -f compose/docker-compose.build.yml up -d --build
```

`compose/docker-compose.build.yml` 会把构建上下文切到 `../bianque-service` 与
`../bianque-frontend`；路径不同时用 `BQ_SERVICE_CONTEXT` / `BQ_FRONTEND_CONTEXT` 覆盖。

## 目录

```
compose/        docker compose（基础文件=镜像形态；build override=源码构建）
helm/bianque/   Helm chart（前后端双 Deployment + PVC + 可选 Ingress）
scripts/        install.sh（compose 一键） / deploy-k8s.sh / smoke.sh
images/         部署仓自有的镜像构建文件（前端静态站）
docs/           快速开始、compose/k8s 细节、配置、离线、升级回滚
versions.env    版本与镜像 ref 单源
```

## 版本与发布

- [`versions.env`](versions.env) 钉定镜像 tag 与两个源仓的构建 commit。
- 推 `v*` tag 时，[release workflow](.github/workflows/release.yml) 会从钉定 commit
  构建 amd64/arm64 双镜像推 GHCR，并打包 Helm chart 作为 Release 资产。
- chart 的 `appVersion` 与镜像 tag 同源；升级 = 改 `versions.env` → 打 tag →
  `docker compose pull` 或 `helm upgrade`。回滚步骤见
  [docs/UPGRADE_ROLLBACK.md](docs/UPGRADE_ROLLBACK.md)。

## 文档

- [docs/QUICKSTART.md](docs/QUICKSTART.md) — 10 分钟从零到可登录
- [docs/COMPOSE.md](docs/COMPOSE.md) — compose 拓扑、卷、profiles、运维
- [docs/KUBERNETES.md](docs/KUBERNETES.md) — chart values、Ingress/TLS、存储
- [docs/CONFIGURATION.md](docs/CONFIGURATION.md) — 配置项与密钥
- [docs/OFFLINE.md](docs/OFFLINE.md) — 内网 / 离线安装
- [docs/UPGRADE_ROLLBACK.md](docs/UPGRADE_ROLLBACK.md) — 升级、备份、回滚

## License

[Apache-2.0](LICENSE)