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

# 2) 逐篇同步 + 注入 frontmatter；指向仓库文件的相对链接（../X）改写为 GitHub URL
#    （只改链接目标，可见文字与源文档不动——站内点 ../X 会 404）
for f in "$SRC"/*.md; do
  base="$(basename "$f")"
  title="$(grep -m1 '^# ' "$f" | sed 's/^# //' || true)"
  [ -n "$title" ] || title="${base%.md}"
  {
    printf -- '---\ntitle: "%s"\n---\n\n' "$title"
    perl -pe 's{\]\(\.\./([^)]+)\)}{ $p=$1; $kind = ($p =~ /\.[^\/]+$/) ? "blob" : "tree"; "](https://github.com/yi-nology/bianque/$kind/main/$p)" }ge' "$f"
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

echo "synced $(find "$DST" -maxdepth 1 -name '*.md' | wc -l | tr -d ' ') pages → site/docs/deploy/"
