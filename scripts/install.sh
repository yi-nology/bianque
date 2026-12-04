#!/usr/bin/env bash
# install.sh — bianque docker compose 一键安装。
#
# 做什么：
#   1. 预检 docker / compose；
#   2. 生成 .env（数据库口令、凭证主密钥、JWT/审批/告警密钥、初始管理员口令）；
#   3. 用模板渲染 etc/config-prod.yaml（占位符 → 真实值）；
#   4. 拉起 PostgreSQL + Redis + NATS + 后端 + 前端，等待就绪并冒烟。
#
# 用法：
#   scripts/install.sh                 # 全流程
#   scripts/install.sh --no-start      # 只生成 .env 与配置，不拉起
#   scripts/install.sh --version 0.2.0 # 覆盖镜像 tag（默认取 versions.env）
#   scripts/install.sh --skip-smoke    # 不跑冒烟
#
# 幂等：重复执行不会覆盖已有 .env / etc/config-prod.yaml，只补空缺的必填项。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_DIR="${ROOT}/compose"
ENV_FILE="${COMPOSE_DIR}/.env"
CONFIG_FILE="${COMPOSE_DIR}/etc/config-prod.yaml"
LOCK_FILE="${COMPOSE_DIR}/.env.lock"

TAG=""
START=1
SMOKE=1

log() { printf '── %s\n' "$*"; }
warn() { printf '⚠️  %s\n' "$*" >&2; }
die() { printf '✗ %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --no-start) START=0; shift ;;
    --skip-smoke) SMOKE=0; shift ;;
    --version) TAG="${2:?--version 需要 tag}"; shift 2 ;;
    -h|--help) usage ;;
    *) die "未知参数: $1（--help 看用法）" ;;
  esac
done

# ── 版本单源 ──
# shellcheck disable=SC1091
. "${ROOT}/versions.env"
TAG="${TAG:-${BIANQUE_VERSION}}"

# ── 预检 ──
log "预检"
command -v docker >/dev/null 2>&1 || die "未找到 docker"
docker info >/dev/null 2>&1 || die "docker daemon 不可达（先启动 Docker）"
docker compose version >/dev/null 2>&1 || die "未找到 docker compose v2 插件"
command -v openssl >/dev/null 2>&1 || die "未找到 openssl（生成密钥用）"
command -v curl >/dev/null 2>&1 || warn "未找到 curl：就绪等待将退化为 sleep，可稍后手工 smoke"
echo "  docker $(docker --version | awk '{print $3}' | tr -d ','), compose $(docker compose version --short)"

# ── .env：不存在则从示例生成 ──
if [ ! -f "${ENV_FILE}" ]; then
  log "生成 .env"
  cp "${COMPOSE_DIR}/.env.example" "${ENV_FILE}"
  chmod 600 "${ENV_FILE}"
fi

gen_hex() { openssl rand -hex "${1:-32}"; }

env_get() {
  # 取 KEY= 后第一个值（不 source，避免特殊字符被 shell 解释）
  sed -n "s/^$1=//p" "${ENV_FILE}" | head -1
}

env_set() {
  local key="$1" val="$2"
  if grep -qE "^${key}=" "${ENV_FILE}"; then
    awk -v k="${key}" -v v="${val}" 'BEGIN{FS=OFS="="} $1==k{print k"="v; next} {print}' \
      "${ENV_FILE}" > "${LOCK_FILE}"
    mv "${LOCK_FILE}" "${ENV_FILE}"
    chmod 600 "${ENV_FILE}"
  else
    printf '%s=%s\n' "${key}" "${val}" >> "${ENV_FILE}"
  fi
}

ensure_secret() {
  local key="$1" gen_len="${2:-32}" val
  val="$(env_get "${key}")"
  if [ -z "${val}" ]; then
    env_set "${key}" "$(gen_hex "${gen_len}")"
    echo "  ${key} = <generated>"
  fi
}

log "补齐密钥"
ensure_secret POSTGRES_PASSWORD 24
ensure_secret BQ_CREDENTIAL_KEY 32
ensure_secret BQ_ADMIN_PASSWORD 12
ensure_secret JWT_SECRET 32
ensure_secret APPROVAL_SECRET 32
ensure_secret ALERT_TOKEN 24

# 端口与 LLM 缺省值（只用于渲染与提示，不强制写入 .env）
BQ_PORT="$(env_get BQ_PORT)"; BQ_PORT="${BQ_PORT:-8900}"
WEB_PORT="$(env_get WEB_PORT)"; WEB_PORT="${WEB_PORT:-8080}"
LLM_BASE_URL="$(env_get LLM_BASE_URL)"; LLM_BASE_URL="${LLM_BASE_URL:-https://api.openai.com/v1}"
LLM_MODEL="$(env_get LLM_MODEL)"; LLM_MODEL="${LLM_MODEL:-gpt-4o-mini}"
LLM_STRONG_MODEL="$(env_get LLM_STRONG_MODEL)"; LLM_STRONG_MODEL="${LLM_STRONG_MODEL:-gpt-4o}"

# ── 配置渲染 ──
mkdir -p "${COMPOSE_DIR}/etc" "${COMPOSE_DIR}/experts" "${COMPOSE_DIR}/knowledge" "${COMPOSE_DIR}/data"
if [ ! -f "${CONFIG_FILE}" ]; then
  log "渲染 etc/config-prod.yaml"
  sed \
    -e "s|<PLACEHOLDER_PG_PASSWORD>|$(env_get POSTGRES_PASSWORD)|g" \
    -e "s|<PLACEHOLDER_JWT_SECRET>|$(env_get JWT_SECRET)|g" \
    -e "s|<PLACEHOLDER_APPROVAL_SECRET>|$(env_get APPROVAL_SECRET)|g" \
    -e "s|<PLACEHOLDER_ALERT_TOKEN>|$(env_get ALERT_TOKEN)|g" \
    -e "s|<PLACEHOLDER_LLM_BASE_URL>|${LLM_BASE_URL}|g" \
    -e "s|<PLACEHOLDER_LLM_MODEL>|${LLM_MODEL}|g" \
    -e "s|<PLACEHOLDER_LLM_STRONG_MODEL>|${LLM_STRONG_MODEL}|g" \
    "${COMPOSE_DIR}/config/config-prod.yaml.example" > "${CONFIG_FILE}"
  chmod 600 "${CONFIG_FILE}"
else
  log "沿用已有 etc/config-prod.yaml"
fi

if [ "${START}" -eq 0 ]; then
  log "只生成文件（--no-start）"
  echo "  .env:                 ${ENV_FILE}"
  echo "  etc/config-prod.yaml: ${CONFIG_FILE}"
  exit 0
fi

# ── 拉起 ──
log "拉取镜像（离线环境失败可忽略，本地已有镜像即可）"
( cd "${COMPOSE_DIR}" && BIANQUE_TAG="${TAG}" docker compose pull --quiet ) || \
  warn "镜像拉取失败：继续用本地已有镜像尝试启动"

log "启动（tag=${TAG}）"
( cd "${COMPOSE_DIR}" && BIANQUE_TAG="${TAG}" docker compose up -d )

# ── 就绪等待 ──
wait_http() {
  local url="$1" seconds="$2" i=0
  if ! command -v curl >/dev/null 2>&1; then
    sleep 10
    return 0
  fi
  while [ "${i}" -lt "${seconds}" ]; do
    if [ "$(curl -sS -o /dev/null -w '%{http_code}' --max-time 4 "${url}" 2>/dev/null)" = "200" ]; then
      return 0
    fi
    i=$((i + 1))
    sleep 2
  done
  return 1
}

log "等待后端就绪（${BQ_PORT}）"
if ! wait_http "http://127.0.0.1:${BQ_PORT}/readyz" 90; then
  warn "后端 180s 内未就绪；最近日志："
  ( cd "${COMPOSE_DIR}" && docker compose logs --tail 40 bianque ) || true
  die "启动失败：查看 docker compose logs"
fi

log "等待前端就绪（${WEB_PORT}）"
if ! wait_http "http://127.0.0.1:${WEB_PORT}/healthz-front" 60; then
  warn "前端 120s 内未就绪；最近日志："
  ( cd "${COMPOSE_DIR}" && docker compose logs --tail 30 frontend ) || true
  die "启动失败：查看 docker compose logs frontend"
fi

# ── 冒烟与摘要 ──
if [ "${SMOKE}" -eq 1 ] && command -v curl >/dev/null 2>&1; then
  log "冒烟"
  bash "${ROOT}/scripts/smoke.sh" --base "http://127.0.0.1:${BQ_PORT}" --web "http://127.0.0.1:${WEB_PORT}" || \
    warn "冒烟未全过（服务已起，可稍后重试 scripts/smoke.sh）"
fi

ADMIN_PW="$(env_get BQ_ADMIN_PASSWORD)"
API_KEY="$(env_get OPENAI_API_KEY)"

cat <<EOF

──────────────────────────────────────────────
bianque 已启动

  控制台:    http://127.0.0.1:${WEB_PORT}
  后端:      http://127.0.0.1:${BQ_PORT}
  管理员:    admin / ${ADMIN_PW}   （首次登录后请改密）
  LLM:       $([ -n "${API_KEY}" ] && echo "已配置 OPENAI_API_KEY" || echo "mock 模式（未配置 OPENAI_API_KEY）")

  目录:      ${COMPOSE_DIR}
  日志:      cd ${COMPOSE_DIR} && docker compose logs -f
  停止:      cd ${COMPOSE_DIR} && docker compose down
──────────────────────────────────────────────
EOF