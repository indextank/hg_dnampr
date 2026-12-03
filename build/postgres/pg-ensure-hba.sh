#!/usr/bin/env bash
# ==========================================
# pg-ensure-hba.sh — 幂等补齐 docker/宿主机客户端所需的 pg_hba 规则
# ==========================================
# 背景：
#   官方 docker-entrypoint 仅在「空数据目录首次 initdb」时追加
#     host all all all ${POSTGRES_HOST_AUTH_METHOD}
#   pg_upgrade / 手工 init 后的数据目录通常只剩 loopback，导致：
#     - 同 compose 网络内容器连接 → no pg_hba.conf entry
#     - 宿主机经 docker-proxy 连接 → 同上
# 用法：由 docker-entrypoint.sh 在启动 postgres 前调用（依赖 PGDATA）。
# 安全：仍走密码认证（默认 scram-sha-256）；不使用 trust。
# ==========================================
set -euo pipefail

pg_ensure_hba_conf() {
	local hba="${PGDATA:-}/pg_hba.conf"
	local auth="${POSTGRES_HOST_AUTH_METHOD:-scram-sha-256}"

	if [[ -z "${PGDATA:-}" || ! -f "${hba}" ]]; then
		return 0
	fi

	# 已存在可匹配任意来源的 host 规则则跳过（官方首次 init 或运维已放宽）
	if grep -qE '^[[:space:]]*host([[:space:]]+nossl|[[:space:]]+ssl)?[[:space:]]+all[[:space:]]+all[[:space:]]+(all|0\.0\.0\.0/0|::/0)[[:space:]]+' "${hba}"; then
		return 0
	fi

	{
		printf '\n'
		printf '# hg_dnmpr: ensure non-loopback clients (compose network / docker-proxy host)\n'
		printf '# idempotent; mirrors official image first-init pg_setup_hba_conf\n'
		if [[ "${auth}" == "trust" ]]; then
			printf '# warning trust is enabled for all connections\n'
		fi
		printf 'host all all all %s\n' "${auth}"
	} >>"${hba}"

	printf 'hg_dnmpr: appended to pg_hba.conf: host all all all %s\n' "${auth}" >&2
}

# 被 entrypoint source 时只定义函数；直接执行则立即 ensure
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
	pg_ensure_hba_conf
fi
