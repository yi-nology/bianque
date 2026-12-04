#!/usr/bin/env bash
# deploy-k8s.sh — bianque Helm 一键部署 / 升级 / 验收。
#
# 用法：
#   scripts/deploy-k8s.sh --namespace bianque --release bianque
#   scripts/deploy-k8s.sh --config my-config.yaml --values my-values.yaml --tag 0.2.0
#   scripts/deploy-k8s.sh --dry-run          # helm 渲染但不 apply
#   scripts/deploy-k8s.sh --smoke            # 部署后 port-forward + 冒烟
#
# 默认值：namespace=bianque / release=bianque / tag=versions.env 的 BIANQUE_VERSION
#         镜像仓库=versions.env 的 BIANQUE_REGISTRY/BIANQUE_IMAGE_ORG
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHART="${ROOT}/helm/bianque"

# shellcheck disable=SC1091
. "${ROOT}/versions.env"

RELEASE="bianque"
NAMESPACE="bianque"
CONFIG=""
VALUES=""
TAG="${BIANQUE_VERSION}"
TIMEOUT="10m"
DRY_RUN=0
DO_SMOKE=0
EXTRA_SETS=()

log() { printf '── %s\n' "$*"; }
die() { printf '✗ %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --release) RELEASE="${2:?--release 需要名字}"; shift 2 ;;
    --namespace|-n) NAMESPACE="${2:?--namespace 需要名字}"; shift 2 ;;
    --config) CONFIG="${2:?--config 需要文件}"; shift 2 ;;
    --values|-f) VALUES="${2:?--values 需要文件}"; shift 2 ;;
    --tag) TAG="${2:?--tag 需要版本}"; shift 2 ;;
    --timeout) TIMEOUT="${2:?--timeout 需要时长}"; shift 2 ;;
    --set) EXTRA_SETS+=("${2:?--set 需要 key=value}"); shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --smoke) DO_SMOKE=1; shift ;;
    -h|--help) usage ;;
    *) die "未知参数: $1（--help 看用法）" ;;
  esac
done

command -v helm >/dev/null 2>&1 || die "未找到 helm"
if [ "${DRY_RUN}" -eq 0 ]; then
  command -v kubectl >/dev/null 2>&1 || die "未找到 kubectl"
  kubectl cluster-info >/dev/null 2>&1 || die "kubectl 连不上集群（检查 kubeconfig）"
fi

IMG_SVC="${BIANQUE_REGISTRY}/${BIANQUE_IMAGE_ORG}/bianque-service"
IMG_WEB="${BIANQUE_REGISTRY}/${BIANQUE_IMAGE_ORG}/bianque-frontend"

USER_ARGS=()
if [ -n "${CONFIG}" ]; then
  [ -f "${CONFIG}" ] || die "配置文件不存在: ${CONFIG}"
  USER_ARGS+=(--set-file "bianque.config=${CONFIG}")
fi
if [ -n "${VALUES}" ]; then
  [ -f "${VALUES}" ] || die "values 文件不存在: ${VALUES}"
  USER_ARGS+=(-f "${VALUES}")
fi
if [ "${#EXTRA_SETS[@]}" -gt 0 ]; then
  for kv in "${EXTRA_SETS[@]}"; do
    USER_ARGS+=(--set "${kv}")
  done
fi

IMAGE_ARGS=(
  --set "image.repository=${IMG_SVC}"
  --set "image.tag=${TAG}"
  --set "frontend.image.repository=${IMG_WEB}"
  --set "frontend.image.tag=${TAG}"
)

if [ "${DRY_RUN}" -eq 1 ]; then
  log "dry-run 渲染（不 apply）"
  helm template "${RELEASE}" "${CHART}" --namespace "${NAMESPACE}" \
    "${IMAGE_ARGS[@]}" "${USER_ARGS[@]}" >/dev/null
  echo "✓ 渲染通过"
  exit 0
fi

log "helm upgrade --install ${RELEASE}（namespace=${NAMESPACE}, tag=${TAG}）"
helm upgrade --install "${RELEASE}" "${CHART}" \
  --namespace "${NAMESPACE}" --create-namespace \
  "${IMAGE_ARGS[@]}" "${USER_ARGS[@]}" \
  --wait --timeout "${TIMEOUT}"

FULLNAME="${RELEASE}-bianque"
log "rollout 验收"
kubectl -n "${NAMESPACE}" rollout status "deploy/${FULLNAME}" --timeout="${TIMEOUT}"
if kubectl -n "${NAMESPACE}" get deploy "${FULLNAME}-web" >/dev/null 2>&1; then
  kubectl -n "${NAMESPACE}" rollout status "deploy/${FULLNAME}-web" --timeout="${TIMEOUT}"
fi

cat <<EOF

──────────────────────────────────────────────
bianque 已部署

  命名空间:  ${NAMESPACE}
  release:   ${RELEASE}
  访问:      kubectl -n ${NAMESPACE} port-forward svc/${FULLNAME}-web 8080:8080
             → http://127.0.0.1:8080
  管理员:    未显式设置口令时，启动日志会打印一次性随机口令：
             kubectl -n ${NAMESPACE} logs deploy/${FULLNAME} | grep -i admin
──────────────────────────────────────────────
EOF

if [ "${DO_SMOKE}" -eq 1 ] && kubectl -n "${NAMESPACE}" get svc "${FULLNAME}-web" >/dev/null 2>&1; then
  log "port-forward + 冒烟"
  kubectl -n "${NAMESPACE}" port-forward "svc/${FULLNAME}-web" 18080:8080 >/dev/null 2>&1 &
  PF_PID=$!
  # shellcheck disable=SC2064
  trap "kill ${PF_PID} 2>/dev/null || true" EXIT
  sleep 3
  bash "${ROOT}/scripts/smoke.sh" --web-only --web "http://127.0.0.1:18080"
fi