---
layout: home

hero:
  name: 扁鹊 智能
  text: '把专业经验，变成 <em>Agent 可执行的工作流</em>。'
  tagline: 描述任务，意图路由自动分派专业角色；多智能体协作、证据与产物留痕，关键动作经审批闸门把关，经验沉淀进知识飞轮。开源，可自主部署。
  image:
    src: /logo.svg
    alt: 扁鹊 智能
  actions:
    - theme: brand
      text: 快速开始
      link: /deploy/QUICKSTART
    - theme: alt
      text: GitHub
      link: https://github.com/yi-nology/bianque

features:
  - title: 专业角色 = 外置领域包
    details: 内置运维（SRE / DBA / 安全 / 网络 / Kubernetes）、研发（代码评审 / 后端 / 前端 / 测试）与产品数据场景预置，一键创建专业角色；新领域接入 = 放包 + 挂 MCP 工具，平台代码零改动。
    icon: 📦
  - title: 全链协作
    details: LLM 驱动「理解 → 分派角色 → 采集证据 → 审批 → 执行」闭环，证据与产物可回放、报告可审计。
    icon: 🩺
  - title: 治理前置
    details: 审批闸门 / RBAC / 凭证四平面 / 审计哈希链——先治理，后执行。
    icon: 🛡️
  - title: 四条对外通路
    details: 控制台（人用）· MCP 工具面（模型用）· OpenAI 兼容端点（SDK 用）· 外部接入面（挂件 + REST + Go SDK）。
    icon: 🔌
  - title: 双部署形态
    details: Docker Compose 单机与 Kubernetes/Helm 跑同一组多架构镜像，版本由 versions.env 单源钉定。
    icon: ⚓
  - title: 零成本试用
    details: 不配 API key 即以 mock 模式启动——界面能点、流程能走，先体验再接入真实 LLM。
    icon: 🚀
---

## 快速开始

```bash
git clone https://github.com/yi-nology/bianque.git
cd bianque
./scripts/install.sh
```

控制台默认落在 `http://127.0.0.1:8080`（后端 `/readyz` 就绪探针）。不配 `OPENAI_API_KEY`
以 mock 模式启动，全流程可点。更多形态与参数见 [部署文档](/deploy/QUICKSTART)。

## 界面预览

![控制台总览](/43-overview-final.png)

![审批卡片](/43-approvals-cards.png)

## 家族仓库

| 仓 | 职责 |
| --- | --- |
| [bianque](https://github.com/yi-nology/bianque) | 部署唯一入口（compose / Helm / 镜像发布） |
| [bianque-service](https://github.com/yi-nology/bianque-service) | Go 后端（编排引擎 / 治理面 / 工具面） |
| [bianque-frontend](https://github.com/yi-nology/bianque-frontend) | Web 控制台（React + Vite + antd） |
| [bianque-hub](https://github.com/yi-nology/bianque-hub) | 领域包内容资产（技能 / 专家 / 工作流） |

<p class="closing-slogan">把专业经验，沉淀为可复用的智能体能力。</p>
