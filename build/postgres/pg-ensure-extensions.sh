#!/usr/bin/env bash
# ==========================================
# pg-ensure-extensions.sh — 幂等创建常用 contrib 扩展
# ==========================================
# 背景：
#   PGDG/alpine 镜像已带 pg_stat_statements 等文件，但默认：
#     1) shared_preload_libraries 为空（需 compose -c 注入）
#     2) 从未执行 CREATE EXTENSION
# 用法：
#   - 首次 init：由 /docker-entrypoint-initdb.d/01-extensions.sh 调用
#   - 已有数据目录：由 docker-entrypoint 在临时 server 上调用一次
# 标记文件：${PGDATA}/.hg_dnmpr_extensions_v2（避免每次启动拉起临时进程）
# ==========================================
set -euo pipefail

# 扩展清单版本；增删扩展时递增，以触发既有库重新 ensure
readonly HG_PG_EXTENSIONS_MARKER_NAME='.hg_dnmpr_extensions_v2'

pg_extensions_marker_path() {
	printf '%s/%s' "${PGDATA:-/var/lib/postgresql/data}" "${HG_PG_EXTENSIONS_MARKER_NAME}"
}

# 在指定库执行 CREATE EXTENSION（幂等）
# 依赖：当前已有可用的本地 psql（临时 server 或 init 阶段）
pg_create_common_extensions() {
	local user="${POSTGRES_USER:-postgres}"
	local db
	local -a dbs=()
	local -A seen=()

	# template1：后续 CREATE DATABASE 继承；postgres / POSTGRES_DB：当前默认库
	for db in template1 postgres "${POSTGRES_DB:-}"; do
		[[ -n "${db}" ]] || continue
		[[ -n "${seen[${db}]+x}" ]] && continue
		seen["${db}"]=1
		dbs+=("${db}")
	done

	local sql
	sql="$(cat <<'EOSQL'
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE EXTENSION IF NOT EXISTS btree_gin;
CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE EXTENSION IF NOT EXISTS pg_prewarm;
EOSQL
)"

	for db in "${dbs[@]}"; do
		printf 'hg_dnmpr: ensuring extensions in database %s\n' "${db}" >&2
		# PGHOST 清空，强制走本地 socket（与官方 docker_process_sql 一致）
		if ! printf '%s\n' "${sql}" | PGHOST= PGHOSTADDR= psql -v ON_ERROR_STOP=1 --username "${user}" --no-password --no-psqlrc --dbname "${db}"; then
			printf 'hg_dnmpr: ERROR creating extensions in %s (is shared_preload_libraries=pg_stat_statements set?)\n' "${db}" >&2
			return 1
		fi
	done

	if [[ -n "${PGDATA:-}" && -d "${PGDATA}" ]]; then
		touch "$(pg_extensions_marker_path)"
	fi
	return 0
}

# 被 entrypoint source 时只定义函数；直接执行则立即创建
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
	pg_create_common_extensions
fi
