#!/usr/bin/env bash
# 首次 initdb 后由官方 entrypoint 执行：在 template1 / postgres 创建常用扩展。
# 要求：临时 postgres 已带 -c shared_preload_libraries=pg_stat_statements（compose command）。
set -euo pipefail

# shellcheck disable=SC1091
. /usr/local/bin/pg-ensure-extensions.sh
pg_create_common_extensions
