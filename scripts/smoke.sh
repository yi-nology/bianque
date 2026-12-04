#!/usr/bin/env bash
# smoke.sh — 部署后冒烟：后端就绪/存活 + 前端静态站 + 版本端点。
#
# 用法：
#   scripts/smoke.sh                                  # 默认本机 8900 / 8080
#   scripts/smoke.sh --base http://host:8900 --web http://host:8080
#   scripts/smoke.sh --web-only --web http://host:8080
#
# 退出码：0=全部通过；1=任一检查失败。
set -uo pipefail

BASE="http://127.0.0.1:8900"
WEB="http://127.0.0.1:8080"
WEB_ONLY=0

while [ $# -gt 0 ]; do
  case "$1" in
    --base) BASE="${2:?--base 需要 URL}"; shift 2 ;;
    --web) WEB="${2:?--web 需要 URL}"; shift 2 ;;
    --web-only) WEB_ONLY=1; shift ;;
    -h|--help) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "未知参数: $1" >&2; exit 1 ;;
  esac
done

PASS=0
FAIL=0

http_code() {
  if command -v curl >/dev/null 2>&1; then
    curl -sS -o /dev/null -w '%{http_code}' --max-time 8 "$1" 2>/dev/null
  else
    # wget 没有只取状态码的干净写法：抓页面成功=200
    if wget -q -T 8 -O /dev/null "$1" 2>/dev/null; then echo 200; else echo 000; fi
  fi
}

check() {
  local name="$1" url="$2" expect="$3" code
  code="$(http_code "$url")"
  if [ "$code" = "$expect" ]; then
    echo "  ✅ ${name}  ${url}  (${code})"
    PASS=$((PASS + 1))
  else
    echo "  ❌ ${name}  ${url}  期望 ${expect}，实得 ${code}" >&2
    FAIL=$((FAIL + 1))
  fi
}

echo "── 后端 ──"
if [ "$WEB_ONLY" -eq 0 ]; then
  check "就绪探针 /readyz" "${BASE}/readyz" 200
  check "存活探针 /healthz" "${BASE}/healthz" 200
  # 版本端点是公开的；失败只提示不判红（旧版本可能没有该端点）
  ver="$(curl -sS --max-time 8 "${BASE}/buildVersion" 2>/dev/null || true)"
  [ -n "$ver" ] && echo "  ℹ️  buildVersion: ${ver}"
else
  echo "  （--web-only：跳过后端检查）"
fi

echo "── 前端 ──"
check "前端探针 /healthz-front" "${WEB}/healthz-front" 200
check "控制台首页 /" "${WEB}/" 200

echo
if [ "$FAIL" -gt 0 ]; then
  echo "✗ 冒烟失败：${FAIL} 项" >&2
  exit 1
fi
echo "✓ 冒烟通过：${PASS} 项"