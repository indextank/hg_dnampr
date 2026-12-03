# ==========================================
# pgvector 镜像（PostgreSQL + pgvector 向量扩展）
# ==========================================
# 策略：基于已构建的 hg_dnmpr_postgres:latest 扩展，apt 安装 postgresql-${PG_MAJOR}-pgvector。
# 优势：完全复用主 PG 镜像的 gosu/entrypoint/locale/PGDG 源等基础设施，零重复维护。
# 依赖：必须先构建 postgres 镜像（build.sh postgres），再构建 pgvector。
# 版本：PG_MAJOR 跟随 env/postgres.env（Compose build.args 传入），勿在 pgvector.env 再钉一份。
#
# context 为项目根（由 compose/stacks/databases.yaml 指定）。

FROM hg_dnmpr_postgres:latest

# 代理仅作为构建参数参与 RUN 指令，不写入最终镜像。
ARG HTTP_PROXY
ARG HTTPS_PROXY
ARG NO_PROXY
ARG CHANGE_SOURCE=false
# 与主 PG 同源；默认与 env/postgres.env 的 PG_MAJOR 一致
ARG PG_MAJOR=19

# PGDG 源已在基础镜像中配置，直接安装对应主版本的 pgvector 扩展包。
RUN set -eux; \
    echo 'Acquire::http::Proxy "false";' > /etc/apt/apt.conf.d/99noproxy; \
    echo 'Acquire::https::Proxy "false";' >> /etc/apt/apt.conf.d/99noproxy; \
    apt-get update; \
    apt-get install -y --no-install-recommends "postgresql-${PG_MAJOR}-pgvector"; \
    rm -rf /var/lib/apt/lists/*; \
    ls -l "/usr/share/postgresql/${PG_MAJOR}/extension/vector"* >/dev/null 2>&1 || { \
        echo "ERROR: pgvector 扩展文件未找到（PG_MAJOR=${PG_MAJOR}），请检查 PGDG 源是否包含 postgresql-${PG_MAJOR}-pgvector"; \
        exit 1; \
    }

# entrypoint / CMD / EXPOSE / STOPSIGNAL 全部继承自基础镜像，无需重复声明。
# 使用时在目标库执行：CREATE EXTENSION IF NOT EXISTS vector;
