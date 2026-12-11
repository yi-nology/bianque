# bianque 项目官网 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** 在部署仓落地 GitHub Pages 官网：VitePress 落地页 + 部署文档六篇站内呈现，push main 即发布。

**Architecture:** `site/` 自包含 VitePress 1.6.4 项目（源根带 `docs/` srcDir 除外）；内容单源 = 仓库根 `docs/` 六篇，构建前由 `scripts/sync-site-docs.sh` 复制并注入 frontmatter 到 gitignore 的 `site/docs/deploy/`；CI `pages.yml` 构建并发布到 Pages（base=`/bianque/`）。

**Tech Stack:** VitePress 1.6.4（本地搜索/暗色自带）、bash 同步脚本、GitHub Actions Pages 官方三件套（configure/upload/deploy）。

**Spec:** `docs/superpowers/specs/2026-12-11-bianque-site-design.md`

## Global Constraints

- 全站中文（`lang: zh-CN`），文案不改写 `docs/` 六篇正文，只注入 frontmatter
- 品牌色 `#4B74FA`（取自 `bianque-frontend/src/themePalettes.ts` 的 `DEFAULT_CUSTOM_COLOR`）
- base path 精确为 `/bianque/`；仓库 = yi-nology/bianque，本机检出 = `~/my_project/bianque-deploy`
- VitePress 锁版本 1.6.4，锁文件提交，CI 用 `npm ci`
- `site/docs/deploy/`、`site/node_modules/`、`site/docs/.vitepress/{dist,cache}` 不入库
- 仓库当前 HEAD = `e13af6b`（= GitHub main，工作树干净）；所有改动落 main 分支
- 本机 github.com 域名当前不可达（api.github.com 可达）——推送是 Task 4 的独立风险，先本地完成全部验证
- 截图素材（现成，直接用）：`~/my_project/bianque/43-overview-final.png`（205KB）、`~/my_project/bianque/43-approvals-cards.png`（173KB）
- 六篇文档 H1（sidebar 标题单源）：QUICKSTART=快速开始（10 分钟）/ COMPOSE=Compose 运维手册 / KUBERNETES=Kubernetes 部署 / CONFIGURATION=配置与密钥 / OFFLINE=离线 / 内网部署 / UPGRADE_ROLLBACK=升级与回滚

---

### Task 1: 站点骨架 + 文档同步脚本（可构建的空站）

**Files:**
- Create: `site/package.json`
- Create: `site/docs/index.md`（最小占位，Task 2 替换为完整落地页）
- Create: `site/.vitepress/config.mts`（最小可用配置）
- Create: `scripts/sync-site-docs.sh`
- Modify: `.gitignore`（追加 site 相关条目）

**Interfaces:**
- Consumes: 根 `docs/*.md` 六篇（既有，不动）
- Produces: `npm run build`（= `vitepress build`，cwd `site/`）；`bash scripts/sync-site-docs.sh` 幂等同步 → `site/docs/deploy/*.md`（含自动生成的 `index.md` 文档首页）

- [x] **Step 1: 写同步脚本**

创建 `scripts/sync-site-docs.sh`：

```bash
#!/usr/bin/env bash
# docs/*.md → site/docs/deploy/（官网文档单源同步；幂等：重复执行结果一致）
# 注入 YAML frontmatter（title 取首个 H1，缺则用文件名）；生成 deploy/index.md 文档首页。
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/docs"
DST="$ROOT/site/docs/deploy"

mkdir -p "$DST"
shopt -s nullglob

# 1) 清掉源里已删除的残留（保留首页 index.md，稍后统一重写）
for f in "$DST"/*.md; do
  base="$(basename "$f")"
  if [ "$base" != "index.md" ] && [ ! -f "$SRC/$base" ]; then
    rm -f "$f"
  fi
done

# 2) 逐篇同步 + 注入 frontmatter
for f in "$SRC"/*.md; do
  base="$(basename "$f")"
  title="$(grep -m1 '^# ' "$f" | sed 's/^# //' || true)"
  [ -n "$title" ] || title="${base%.md}"
  {
    printf -- '---\ntitle: "%s"\n---\n\n' "$title"
    cat "$f"
  } > "$DST/$base"
done

# 3) 文档首页（固定内容，每次重写保证幂等）
cat > "$DST/index.md" <<'EOF'
---
title: "部署文档"
---

# 部署文档

扁鹊（Bianque）家族的部署唯一入口。两种形态跑同一组镜像：

| 形态 | 适用 | 文档 |
| --- | --- | --- |
| Docker Compose | 单机 / 内网主机 / 快速试用 | [快速开始](QUICKSTART.md) · [Compose 运维手册](COMPOSE.md) |
| Kubernetes（Helm） | K8s / K3s 集群 | [Kubernetes 部署](KUBERNETES.md) |

通用：[配置与密钥](CONFIGURATION.md) · [离线 / 内网部署](OFFLINE.md) · [升级与回滚](UPGRADE_ROLLBACK.md)
EOF

echo "synced $(ls "$DST"/*.md | wc -l | tr -d ' ') pages → site/docs/deploy/"
```

- [x] **Step 2: 赋权并跑两次验证幂等**

Run: `chmod +x scripts/sync-site-docs.sh && bash scripts/sync-site-docs.sh && cp -r site/docs/deploy /tmp/deploy-check && bash scripts/sync-site-docs.sh && diff -r /tmp/deploy-check site/docs/deploy && echo IDEMPOTENT`
Expected: 两次输出 `synced 7 pages → site/docs/deploy/`（六篇+index），`IDEMPOTENT`

- [x] **Step 3: 创建最小站点骨架**

`site/package.json`：

```json
{
  "name": "bianque-site",
  "private": true,
  "type": "module",
  "scripts": {
    "dev": "vitepress dev",
    "build": "vitepress build",
    "preview": "vitepress preview"
  },
  "devDependencies": {
    "vitepress": "1.6.4"
  }
}
```

> 执行期修正：CLI 位置参数是 root（含 `.vitepress/` 的目录），**不能**写
> `vitepress build docs`（那会把 root 指到 site/docs，配置文件不加载）。
> 源根用 config `srcDir: 'docs'` 表达；产物目录 = `<root>/.vitepress/dist`
> 即 `site/.vitepress/dist`（outDir 默认值，源码 17434 行实证）。

`site/docs/index.md`（占位，Task 2 替换）：

```md
---
layout: home
hero:
  name: 扁鹊 Bianque
  text: 智能运维诊断平台
  actions:
    - theme: brand
      text: 文档
      link: /deploy/
---
```

`site/.vitepress/config.mts`（最小版；Task 3 补 nav/sidebar/search）：

```ts
import { defineConfig } from 'vitepress'

export default defineConfig({
  title: '扁鹊 Bianque',
  description: '面向 Linux 服务器的通用智能运维诊断平台',
  base: '/bianque/',
  lang: 'zh-CN',
  srcDir: 'docs',
  cleanUrls: true,
  // docs/ 六篇正文含指向仓库文件的相对链接（../compose/... 等），站点内不可解析；
  // 按 spec「正文不动」豁免含 ../ 的链接，站内链接仍正常检查。
  ignoreDeadLinks: [/\.\.\//],
})
```

- [x] **Step 4: .gitignore 追加**

在根 `.gitignore` 追加：

```
# bianque site (VitePress)
site/node_modules/
site/docs/deploy/
site/.vitepress/dist/
site/.vitepress/cache/
site/.vitepress/.temp/
```

（`site/docs/deploy/` 是生成物——单源 = 根 `docs/`；outDir/cache/temp 在 root 即
`site/.vitepress/` 下，见 Step 3 执行期修正注。）

- [x] **Step 5: 安装依赖并首次构建**

Run: `cd site && npm install && npm run build`
Expected: 构建成功，产出 `site/.vitepress/dist/index.html` 与
`site/.vitepress/dist/deploy/{index,QUICKSTART,COMPOSE,KUBERNETES,CONFIGURATION,OFFLINE,UPGRADE_ROLLBACK}.html`
（首跑若报 7 条 dead link——`../compose/...` 等仓库文件链接——即 Step 3
`ignoreDeadLinks` 未生效，检查 root/srcDir 是否按修正注配置）
（若 public 目录/输出路径与预期不符，以实际产物为准记录，后续任务按实际路径走）

- [x] **Step 6: Commit**

```bash
git add scripts/sync-site-docs.sh site/package.json site/package-lock.json site/docs/index.md site/.vitepress/config.mts .gitignore docs/superpowers/
git commit -m "feat(site): VitePress 骨架 + 部署文档同步脚本"
```

---

### Task 2: 落地页（hero / 特性六卡 / 快速开始 / 截图 / 页脚）

**Files:**
- Modify: `site/docs/index.md`（整页替换）
- Create: `site/.vitepress/theme/index.ts`、`site/.vitepress/theme/custom.css`
- Create: `site/docs/public/43-overview-final.png`、`site/docs/public/43-approvals-cards.png`（从工作区复制）
- Create: `site/docs/public/logo.svg`（favicon）

**Interfaces:**
- Consumes: Task 1 的 `npm run build`
- Produces: 落地页完整内容；品牌 CSS 变量 `--vp-c-brand-*`（后续任务复用）

- [x] **Step 1: 复制截图素材**

```bash
mkdir -p site/docs/public
cp ~/my_project/bianque/43-overview-final.png ~/my_project/bianque/43-approvals-cards.png site/docs/public/
```

- [x] **Step 2: 创建 favicon**

`site/docs/public/logo.svg`：

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <rect width="64" height="64" rx="14" fill="#4B74FA"/>
  <text x="32" y="44" font-size="34" text-anchor="middle"
        fill="#fff" font-family="PingFang SC, Noto Sans SC, sans-serif">扁</text>
</svg>
```

- [x] **Step 3: 写完整落地页**

`site/docs/index.md` 整页替换为：

```md
---
layout: home

hero:
  name: 扁鹊 Bianque
  text: 通用智能运维诊断平台
  tagline: 望闻问切——采集 → 判读 → 根因 → 方案 → 审批 → 执行；治理前置，权限即拓扑。
  image:
    src: /logo.svg
    alt: 扁鹊
  actions:
    - theme: brand
      text: 快速开始
      link: /deploy/QUICKSTART
    - theme: alt
      text: GitHub
      link: https://github.com/yi-nology/bianque

features:
  - title: 专家 = 外置领域包
    details: 新领域接入 = 放包 + 挂 MCP 工具，平台代码零改动；控制台扩展中心可启停、重载、编辑、装包。
    icon: 📦
  - title: 全链诊断
    details: LLM 驱动「采集 → 判读 → 根因 → 方案 → 审批 → 执行」闭环，证据可回放、报告可审计。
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
| [bianque-hub](https://github.com/yi-nology/bianque-hub) | 领域包内容资产（技能 / 专家 / 诊断链） |
```

- [x] **Step 4: 主题扩展与品牌色**

`site/.vitepress/theme/index.ts`：

```ts
import DefaultTheme from 'vitepress/theme'
import './custom.css'

export default DefaultTheme
```

`site/.vitepress/theme/custom.css`：

```css
/* 品牌色：#4B74FA（bianque-frontend DEFAULT_CUSTOM_COLOR） */
:root {
  --vp-c-brand-1: #4b74fa;
  --vp-c-brand-2: #3b5ee8;
  --vp-c-brand-3: #2f4dd1;
  --vp-c-brand-soft: rgba(75, 116, 250, 0.14);
}
.dark {
  --vp-c-brand-1: #8ba3ff;
  --vp-c-brand-2: #4b74fa;
  --vp-c-brand-3: #3b5ee8;
  --vp-c-brand-soft: rgba(75, 116, 250, 0.16);
}
/* 首页 hero 渐变底色（浅色态轻微品牌 tint） */
.VPHero .name {
  background: linear-gradient(120deg, #4b74fa 0%, #7c3aed 100%);
  -webkit-background-clip: text;
  background-clip: text;
}
```

- [x] **Step 5: config 注册 favicon**

`site/.vitepress/config.mts` 的 `defineConfig` 内追加：

```ts
  head: [['link', { rel: 'icon', type: 'image/svg+xml', href: '/bianque/logo.svg' }]],
```

- [x] **Step 6: 构建 + preview 走查**

Run: `cd site && npm run build && npm run preview -- --port 4173`
浏览器走查（`http://127.0.0.1:4173/bianque/`）：hero 两按钮、六卡、代码块、两张截图显示、家族表格、favicon、暗色切换、移动端宽度。截图存证。
Expected: 全部可见无 404（图片若 404，说明 public 目录位置不符——把 `site/docs/public/` 移到 `site/docs/.vitepress/public/` 或在 config 设 `srcDir`/`publicDir` 后重建，以实际可用为准）

- [x] **Step 7: Commit**

```bash
git add site/
git commit -m "feat(site): 落地页——hero/特性六卡/快速开始/截图/品牌色"
```

---

### Task 3: 文档站接线（nav / sidebar / 本地搜索 / 六篇）

**Files:**
- Modify: `site/.vitepress/config.mts`（补 themeConfig）
- Modify: `site/docs/index.md`（hero CTA 已指向 `/deploy/QUICKSTART`，此处仅核对）
- Test: `scripts/sync-site-docs.sh` 产物 + build + preview

**Interfaces:**
- Consumes: Task 1 同步脚本（`site/docs/deploy/*.md`）；Task 2 构建链
- Produces: 完整 `themeConfig`（nav/sidebar/search/footer）——后续 CI 任务直接构建同一配置

- [x] **Step 1: 扩展 config.mts**

整文件替换为：

```ts
import { defineConfig } from 'vitepress'

export default defineConfig({
  title: '扁鹊 Bianque',
  description: '面向 Linux 服务器的通用智能运维诊断平台——采集 → 判读 → 根因 → 方案 → 审批 → 执行',
  base: '/bianque/',
  lang: 'zh-CN',
  cleanUrls: true,
  lastUpdated: true,
  head: [['link', { rel: 'icon', type: 'image/svg+xml', href: '/bianque/logo.svg' }]],
  themeConfig: {
    nav: [
      { text: '首页', link: '/' },
      { text: '文档', link: '/deploy/' },
      { text: 'GitHub', link: 'https://github.com/yi-nology/bianque' },
    ],
    sidebar: {
      '/deploy/': [
        {
          text: '部署',
          items: [
            { text: '快速开始（10 分钟）', link: '/deploy/QUICKSTART' },
            { text: 'Compose 运维手册', link: '/deploy/COMPOSE' },
            { text: 'Kubernetes 部署', link: '/deploy/KUBERNETES' },
            { text: '配置与密钥', link: '/deploy/CONFIGURATION' },
            { text: '离线 / 内网部署', link: '/deploy/OFFLINE' },
            { text: '升级与回滚', link: '/deploy/UPGRADE_ROLLBACK' },
          ],
        },
      ],
    },
    search: { provider: 'local' },
    outline: { label: '本页目录', level: [2, 3] },
    docFooter: { prev: '上一篇', next: '下一篇' },
    darkModeSwitchLabel: '主题',
    sidebarMenuLabel: '菜单',
    returnToTopLabel: '回到顶部',
    lastUpdatedText: '最后更新',
    footer: {
      message: 'MIT License · 望闻问切，治理前置',
      copyright: '© 2026 yi-nology',
    },
  },
})
```

（sidebar 六项标题 = Global Constraints 里各文件 H1，与同步脚本注入的 `title` 一致。）

- [x] **Step 2: 同步 + 构建**

Run: `bash scripts/sync-site-docs.sh && cd site && npm run build`
Expected: `synced 7 pages`，构建零报错，`site/.vitepress/dist/deploy/` 下有六篇 + index

- [x] **Step 3: preview 六页走查**

Run: `cd site && npm run preview -- --port 4173`
逐项核对 `http://127.0.0.1:4173/bianque/deploy/`：
- 侧栏六项齐全、标题与 H1 一致，逐页打开正文完整（含代码块/表格）
- 顶栏「文档」高亮；顶栏/侧栏暗色正常
- 本地搜索（Ctrl/Cmd+K）能搜到六篇内的词（如「StorageClass」「回滚」）
- 落地页 hero「快速开始」CTA 跳到 `/deploy/QUICKSTART`
Expected: 全过

- [x] **Step 4: 同源验证**

改根 `docs/QUICKSTART.md` 首段加一句「（同源测试）」→ 重建 → 页内可见该句 → `git checkout docs/QUICKSTART.md` 还原 → 再重建还原现场。
Expected: 站点跟随源文件变化

- [x] **Step 5: Commit**

```bash
git add site/.vitepress/
git commit -m "feat(site): 文档站接线——nav/sidebar/本地搜索/中文文案"
```

---

### Task 4: CI 发布 + 推送上线

**Files:**
- Create: `.github/workflows/pages.yml`
- Modify: 无（复用前三任务产物）

**Interfaces:**
- Consumes: Task 1–3 全部产物（build 命令 `cd site && npm ci && …`）
- Produces: `https://yi-nology.github.io/bianque/` 线上站点

- [x] **Step 1: 写 workflow**

`.github/workflows/pages.yml`：

```yaml
name: Deploy GitHub Pages

on:
  push:
    branches: [main]
    paths:
      - 'site/**'
      - 'docs/**'
      - 'scripts/sync-site-docs.sh'
      - '.github/workflows/pages.yml'
  workflow_dispatch:

permissions:
  contents: read
  pages: write
  id-token: write

concurrency:
  group: pages
  cancel-in-progress: true

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: 22
          cache: npm
          cache-dependency-path: site/package-lock.json
      - name: Install
        working-directory: site
        run: npm ci
      - name: Sync docs (single source: docs/ → site/docs/deploy/)
        run: bash scripts/sync-site-docs.sh
      - name: Build
        working-directory: site
        run: npm run build
      - uses: actions/configure-pages@v5
      - uses: actions/upload-pages-artifact@v3
        with:
          path: site/.vitepress/dist

  deploy:
    needs: build
    runs-on: ubuntu-latest
    environment:
      name: github-pages
      url: ${{ steps.deployment.outputs.page_url }}
    steps:
      - id: deployment
        uses: actions/deploy-pages@v4
```

- [x] **Step 2: 本地全量复刻 CI 步骤**

Run: `bash scripts/sync-site-docs.sh && cd site && rm -rf node_modules && npm ci && npm run build`
Expected: 冻结安装 + 构建全绿（与 CI 同命令）

- [x] **Step 3: 推送 main**

先试常规推送：

```bash
git add .github/workflows/pages.yml
git commit -m "ci(site): GitHub Pages 构建发布工作流"
git push origin main
```

Expected: 推送成功
**若 github.com 持续不可达**（已知现状：域名级超时，api.github.com 通）——用 gh api 走
git data API 补推本次全部提交（脚本放 `/tmp/gh-push.sh`，不入库）：

```bash
#!/usr/bin/env bash
# 用法: /tmp/gh-push.sh <repo> <branch> <base_sha> <file...>
# 把工作树相对 base_sha 的文件逐个建 blob → tree → commit → 更新 ref（单 commit 扁平推送）
set -euo pipefail
REPO="$1"; BRANCH="$2"; BASE="$3"; shift 3
TREE_ENTRIES="[]"
for f in "$@"; do
  sha=$(gh api "/repos/$REPO/git/blobs" -f content=@"$f" -f encoding=base64 --jq .sha)
  TREE_ENTRIES=$(echo "$TREE_ENTRIES" | jq --arg p "$f" --arg s "$sha" '. + [{path:$p, mode:"100644", type:"blob", sha:$s}]')
done
TREE=$(gh api "/repos/$REPO/git/trees" -f base_tree="$BASE" --input <(echo "{\"tree\":$TREE_ENTRIES}") --jq .sha)
COMMIT=$(gh api "/repos/$REPO/git/commits" -f message="$(git log -1 --format=%s)" -f tree="$TREE" --jq .sha)
gh api -X PATCH "/repos/$REPO/git/refs/heads/$BRANCH" -f sha="$COMMIT" --jq .object.sha
```

推送后核对 `gh api repos/yi-nology/bianque/commits/main --jq .sha` = 本地 HEAD。
（若被拒 fast-forward，先 `git fetch` 用 api 读回远端提交对象对齐——以远端不丢提交为先。）

- [x] **Step 4: 启用 Pages 并盯 CI**

```bash
gh api -X POST repos/yi-nology/bianque/pages -f build_type=workflow 2>&1 || gh api repos/yi-nology/bianque/pages --jq .build_type
gh run watch --repo yi-nology/bianque --exit-status 2>&1 | tail -5
```

Expected: Pages source = GitHub Actions；`Deploy GitHub Pages` workflow 绿
（若 API 启用失败，提示用户在 Settings → Pages → Source 选 GitHub Actions，一次性操作）

- [x] **Step 5: 线上走查**

`https://yi-nology.github.io/bianque/`：落地页、六篇文档、搜索、暗色、favicon、图片
（新发布需等 1–2 分钟 CDN）。截图存证。
Expected: 与本地 preview 一致，无 404

- [x] **Step 6: 收尾**

更新本计划勾选状态；向用户汇报：URL、commit 列表、Pages 设置是否需要人工点选。

---

## Self-Review 记录

1. **Spec coverage**：§3 目录/同源策略→T1；§4 落地页→T2；§5 导航→T3；§6 CI→T4；§7 验证五条→T1-S2（幂等）、T2-S6/T3-S3（走查）、T3-S4（同源）、T4-S4/S5（CI+线上）；§8 推送回退→T4-S3。无缺口。
2. **Placeholder scan**：无 TBD/TODO；所有代码块给全文；「以实际为准」仅出现在有实证步骤的 public 目录歧义处（T2-S6 含两步回退动作）。
3. **Type/名称一致性**：build 入口 = `vitepress build`（root=site/，srcDir=docs，执行期修正）；产物路径一致 `site/.vitepress/dist`（T1 修正注/T3-S2/T4 workflow）；同步产物七页（六+index）在 T1/T3 一致；sidebar 六标题与 H1 表一致。
