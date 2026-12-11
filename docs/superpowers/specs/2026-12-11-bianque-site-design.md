# bianque 项目官网（落地页 + 文档站）设计

- 状态：已获用户批准（2026-12-11，「你来搞吧」）
- 仓库：yi-nology/bianque（部署仓，本机检出 `~/my_project/bianque-deploy`）
- 发布目标：GitHub Pages → `https://yi-nology.github.io/bianque/`

## 1. 目标

为 bianque 家族做一个对外的项目官网：首屏讲清楚「扁鹊是什么」，并把既有部署文档
六篇呈现为站内文档站，带本地搜索与暗色模式。单一内容源、零后端、推 main 即发布。

## 2. 非目标（本期不做）

- 产品/架构文档（service 仓的 ARCHITECTURE / PACK_GUIDE 等）——第二期再并入
- 英文版、自定义域名、评论/访问统计
- 对既有 `docs/` 六篇的内容改写（只做搬运与 frontmatter 注入，正文不动；
  **例外**：指向仓库文件的相对链接 `../X` 在同步副本中改写为 GitHub blob/tree URL——
  只改链接目标不改可见文字，否则站内点击 404，源文档不受影响）

## 3. 目录结构

```
bianque-deploy/                  # 仓库根
├── docs/                        # 既有部署文档六篇（唯一内容源，原位不动）
│   ├── QUICKSTART.md
│   ├── COMPOSE.md
│   ├── KUBERNETES.md
│   ├── CONFIGURATION.md
│   ├── OFFLINE.md
│   └── UPGRADE_ROLLBACK.md
├── site/
│   ├── package.json             # vitepress 依赖（锁文件一并提交）
│   ├── .vitepress/
│   │   ├── config.mts           # base=/bianque/、nav、sidebar、搜索、中文字体
│   │   └── theme/
│   │       ├── index.ts         # 扩展组件（若有）
│   │       └── custom.css       # 品牌色/首页/截图区样式
│   ├── docs/
│   │   ├── index.md             # 落地页（VitePress home layout 深度定制）
│   │   ├── public/              # 静态资源：截图（压缩）、favicon
│   │   └── deploy/              # 构建时由同步脚本生成（git 忽略）
│   │       ├── index.md         # 文档首页/快速开始
│   │       └── *.md             # 其余五篇
├── scripts/sync-site-docs.sh    # docs/*.md → site/docs/deploy/ + frontmatter 注入
├── .github/workflows/pages.yml  # push main → build → deploy Pages
└── .gitignore                   # 补 site/docs/deploy/、site/node_modules、dist 等
```

### 文档同源策略

`sync-site-docs.sh` 在构建前把 `docs/` 六篇复制到 `site/docs/deploy/`：

- 逐篇注入 YAML frontmatter（`title:` 取自文件首个 H1，缺则用文件名）；
- 幂等：重复执行结果一致；源文件增删会反映到下次构建（以脚本扫描结果为准，
  不在 config 里硬编码六篇之外的清单——sidebar 按目录约定列出）。
- `site/docs/deploy/` 不入库（gitignore），保证「唯一内容源 = docs/」。

## 4. 落地页（`site/docs/index.md`）

VitePress 默认 home layout（hero + features）深度定制，全中文：

1. **Hero**：名称「扁鹊 Bianque」；定位一句——面向 Linux 服务器的通用智能运维
   诊断平台；副标走望闻问切叙事（采集 → 判读 → 根因 → 方案 → 审批 → 执行）；
   两个 CTA：「快速开始」→ 文档；「GitHub」→ 仓库地址。
2. **特性六卡**：
   - 专家 = 外置领域包（放包即接入，平台零改动）
   - 全链诊断：采集→判读→根因→方案→审批→执行
   - 治理前置：审批闸门 / RBAC / 凭证四平面 / 审计哈希链
   - 四条对外通路：控制台 / MCP / OpenAI 兼容端点 / 外部接入面
   - 双部署形态：Docker Compose 与 Kubernetes（Helm）同镜像
   - mock 模式零成本试用（无 key 即可体验全流程）
3. **快速开始代码块**：`git clone … && cd bianque && ./scripts/install.sh` 三条命令。
4. **截图区**：选 1–2 张既有截图（43 总览、审批卡），压缩后放 `site/docs/public/`。
5. **页脚**：家族四仓链接（bianque / -service / -frontend / -hub）+ License。

品牌色沿用控制台主色（实现时从 bianque-frontend 主题取值，避免拍脑袋）。

## 5. 文档站导航

- 顶栏 nav：首页 | 文档 | GitHub
- 侧栏（`deploy/` 分组）：快速开始 / Docker Compose / Kubernetes / 配置参考 /
  离线安装 / 升级回滚
- VitePress 自带：本地全文搜索（localSearch）、暗色模式、移动端适配、
  上/下页链接——均启用，不自研。

## 6. CI（`.github/workflows/pages.yml`）

- 触发：push 到 `main`（路径过滤 `site/**`、`docs/**`、`scripts/sync-site-docs.sh`、
  workflow 自身）；另加 `workflow_dispatch` 手动触发。
- 步骤：checkout → setup Node（LTS，缓存 pnpm/npm store）→ install →
  `sync-site-docs.sh` → `vitepress build` → `actions/upload-pages-artifact` →
  `actions/deploy-pages`。
- 权限：`pages: write` + `id-token: write`；concurrency 按 Pages 分组取消进行中的。
- 仓库 Settings → Pages → Source 需切到 GitHub Actions（一次性人工操作，已在
  交付说明中标注）。

## 7. 验证（完成判据）

1. `bash scripts/sync-site-docs.sh` 幂等（跑两次 diff 为空）；
2. `pnpm build`（site/ 内）零报错，产物含落地页与六篇文档页；
3. 本地 preview 走查：落地页、六篇文档、侧栏跳转、搜索、暗色模式、移动宽度；
4. 改 `docs/QUICKSTART.md` 一句 → 重建 → 站内对应页变化（同源验证）；
5. 推 main → Pages workflow 绿 → `https://yi-nology.github.io/bianque/` 线上
   走查一遍（若 github.com 持续不通，回退方案见 §8）。

## 8. 风险与回退

- **github.com 连通性**：本机当前 github.com 域名不可达（api.github.com 可达）。
  推送若持续失败，用 gh api（git data API）走 api.github.com 提交；CI 在
  GitHub 云端运行不受本机网络影响。
- **Pages 首次启用**：若 API/网页均未能启用 Pages，需要用户在仓库设置里点一次。
- **VitePress 大版本差异**：锁文件提交，CI 用 `--frozen-lockfile`（或 npm ci）
  保证本地/CI 一致。
