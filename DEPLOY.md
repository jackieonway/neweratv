# 拉取镜像并部署 NewEraTV

需要 Docker Engine 和 Docker Compose v2，不需要下载源码或安装 Rust、Node.js。镜像托管于 `ghcr.io/jackieonway/neweratv`。部署前，请从 [版本发布页](https://github.com/jackieonway/neweratv/releases) 获取实际的镜像标签。下面用 `1.0.0` 举例，不代表该版本已经发布。使用固定版本，便于回滚。

选择一种方式：**没有数据库，走方案 A；已有 PostgreSQL，走方案 B**。两套配置不能混在同一个 `compose.yaml` 中。

## A. Compose 同时运行应用和 PostgreSQL

在空部署目录中创建 `compose.yaml`：

```yaml
name: neweratv
services:
  app:
    image: ${NEWERATV_IMAGE:?请在 .env 中设置镜像标签}
    restart: unless-stopped
    ports:
      - '127.0.0.1:${NEWERATV_PORT:-8080}:8080'
    environment:
      NEWERATV_USERNAME: ${NEWERATV_USERNAME:?请设置站长用户名}
      NEWERATV_PASSWORD: ${NEWERATV_PASSWORD:?请设置站长密码}
      DATABASE_URL: postgres://neweratv:${POSTGRES_PASSWORD:?请设置数据库密码}@postgres:5432/neweratv
    depends_on:
      postgres:
        condition: service_healthy

  postgres:
    image: postgres:16-alpine
    restart: unless-stopped
    environment:
      POSTGRES_DB: neweratv
      POSTGRES_USER: neweratv
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:?请设置数据库密码}
    volumes:
      - postgres-data:/var/lib/postgresql/data
    healthcheck:
      test: ['CMD-SHELL', 'pg_isready -U neweratv -d neweratv']
      interval: 5s
      timeout: 5s
      retries: 12

volumes:
  postgres-data:
```

在同一目录创建 `.env`，将两个示例密码替换为**不同的强随机密码**。数据库密码可用 `openssl rand -hex 32` 生成，以免拼接数据库 URL 时还需要转义。

```dotenv
NEWERATV_IMAGE=ghcr.io/jackieonway/neweratv:1.0.0
NEWERATV_PORT=8080
NEWERATV_USERNAME=admin
NEWERATV_PASSWORD='替换为站长密码'
POSTGRES_PASSWORD='替换为十六进制随机密码'
```

PostgreSQL 不映射宿主机端口；应用通过 Compose 网络用 `postgres:5432` 连接。**不要把数据库地址改成 `localhost`**：在应用容器内，它指向应用容器本身。

## B. 连接已有的 PostgreSQL

先在已有 PostgreSQL 实例中创建专用数据库和登录角色，并让该角色拥有其数据库及应用使用的 schema 创建权限。可在 `psql` 中以数据库管理员身份执行：

```sql
CREATE ROLE neweratv LOGIN;
\password neweratv
CREATE DATABASE neweratv OWNER neweratv;
```

使用新库时，NewEraTV 会在启动时自动建表，无需再执行应用建表脚本。对已有库，确保应用角色能读写已有表；不要将其他应用的数据放进同一个库。允许 Docker 宿主机或容器实际出口地址访问数据库端口，不要将 PostgreSQL 暴露给公网。

在部署目录中创建 `compose.yaml`：

```yaml
name: neweratv
services:
  app:
    image: ${NEWERATV_IMAGE:?请在 .env 中设置镜像标签}
    restart: unless-stopped
    ports:
      - '127.0.0.1:${NEWERATV_PORT:-8080}:8080'
    environment:
      NEWERATV_USERNAME: ${NEWERATV_USERNAME:?请设置站长用户名}
      NEWERATV_PASSWORD: ${NEWERATV_PASSWORD:?请设置站长密码}
      DATABASE_URL: ${DATABASE_URL:?请配置 PostgreSQL 连接地址}
```

对应的 `.env`：

```dotenv
NEWERATV_IMAGE=ghcr.io/jackieonway/neweratv:1.0.0
NEWERATV_PORT=8080
NEWERATV_USERNAME=admin
NEWERATV_PASSWORD='替换为站长密码'
DATABASE_URL='postgres://neweratv:替换为URL编码后的数据库密码@postgres.example.net:5432/neweratv?sslmode=verify-full'
```

- `postgres.example.net` 应替换为容器能解析并访问的真实数据库地址。另一套 Compose 的数据库也可通过共享 Docker 网络访问，但两个服务必须加入同一个网络，并使用服务名或网络别名。
- 用户名或密码中的 `@`、`:`、`/`、`#`、`%` 等字符须按 URL 组件做百分号编码；`.env` 的引号不能替代 URL 编码。
- 远程数据库示例启用了 TLS 证书和主机名校验。数据库证书的主机名须匹配连接地址。使用私有 CA 时，把供应商提供的 CA 证书保存为部署目录的 `postgres-ca.pem`，在 `app.volumes` 添加 `./postgres-ca.pem:/etc/neweratv/postgres-ca.pem:ro`，并在 `app.environment` 添加 `PGSSLROOTCERT: /etc/neweratv/postgres-ca.pem`。

## 启动与检查

在 `compose.yaml` 所在目录执行：

```sh
chmod 600 .env
docker compose config --quiet
docker compose pull
docker compose up -d --no-build
docker compose ps
docker compose logs --tail=100 app
curl -fsS http://127.0.0.1:8080/api/server-config
```

在部署主机打开 `http://127.0.0.1:8080/login`，使用 `.env` 中的站长账号登录。两个配置默认只在宿主机回环地址监听；需要公网访问时，用 HTTPS 反向代理转发到应用，并正确设置 `X-Forwarded-Proto`。若修改了 `NEWERATV_PORT`，检查命令和反代的上游地址也要改成对应端口。对于流式搜索与源验证（`/api/search/ws`、`/api/admin/source/validate`）及媒体转发路径，应关闭代理缓冲并适当放宽读超时。

`docker compose up -d` 会按配置重建需要更新的应用容器；只执行 `docker compose restart app` **不会**读取修改后的环境变量。若数据库连不上，先查 `docker compose logs app`，再检查 DNS、端口、防火墙、数据库用户权限及 TLS 设置。

## 数据存在哪里，如何备份

| 内容 | 存放位置 |
| --- | --- |
| 普通用户、后台配置、播放记录、收藏、搜索记录 | PostgreSQL |
| 站长账号、镜像标签和数据库连接配置 | 部署目录 `.env`，另行保管 |
| 前端静态文件 | 已嵌入镜像；应用容器不需要挂载数据卷 |

- **方案 A**：数据库写入命名卷 `neweratv_postgres-data`。删除或重建应用容器不会影响该卷；`docker compose down` 默认保留它。**不要执行 `docker compose down -v` 或手工删除该卷**。更改 Compose 项目名会选用不同的卷，看起来像一套新数据库。既有卷的数据库密码也不会因修改 `.env` 中的 `POSTGRES_PASSWORD` 而自动改变，改密必须在数据库中执行并同步更新连接配置。
- **方案 B**：数据保存在外部 PostgreSQL，卷、快照和备份由该实例负责。删除应用容器不会删除数据库，但切换 `DATABASE_URL` 不会替你迁移数据。

### PostgreSQL 落盘到宿主机指定目录

只适用于方案 A。命名卷本身也会落盘，只是目录由 Docker 管理；可用 `docker volume inspect neweratv_postgres-data --format '{{ .Mountpoint }}'` 查看它在 **Docker 守护进程所在主机**上的路径。如果希望自己指定磁盘或目录，可以改用宿主机目录挂载。

在 Docker 主机上先创建数据目录，例如 `/srv/neweratv/postgres`。把方案 A 中 `postgres` 服务的 `volumes` 项换成下面的配置，并移除文件底部的顶层 `volumes: postgres-data:` 定义。`/var/lib/postgresql/data` 是本指南使用的 `postgres:16-alpine` 的数据目录：

```yaml
    volumes:
      - type: bind
        source: /srv/neweratv/postgres
        target: /var/lib/postgresql/data
        bind:
          create_host_path: false
```

```sh
sudo mkdir -p /srv/neweratv/postgres
docker compose config --quiet
docker compose up -d --no-build
docker inspect --format '{{range .Mounts}}{{println .Type .Source "->" .Destination}}{{end}}' \
  "$(docker compose ps -q postgres)"
```

检查输出含 `bind /srv/neweratv/postgres -> /var/lib/postgresql/data`。新部署使用空目录；WSL 上优先使用 Linux 文件系统中的目录，不要放在 `/mnt/c`。目录需对容器内的 PostgreSQL 用户可写，不要用 `chmod 777` 绕过权限问题。

**已有数据时不要直接把命名卷改成空目录。** 切换挂载不会移动原数据，空目录会让 PostgreSQL 初始化一个新库。先停止应用写入、对原库做下文的 `pg_dump`，再切换到新目录、启动 PostgreSQL 并恢复备份；确认账号、配置和记录都在后再启动应用。验证完成前保留原命名卷，不要删除或直接复制运行中的数据目录。

### 备份与恢复

迁移、升级或重置前，建议先做数据库级备份。方案 A 示例（不把密码写入命令）：

```sh
umask 077
docker compose exec -T postgres pg_dump -U neweratv -d neweratv -Fc \
  > "neweratv-$(date +%Y%m%d).dump"
```

方案 B 用数据库供应商的备份功能，或从能连到库的环境用匹配数据库版本的 `pg_dump -Fc` 导出。把备份复制到独立存储；命名卷不是备份。恢复时先停止应用写入，将备份用 `pg_restore --exit-on-error --no-owner` 恢复到空的专用数据库，确认角色权限后再让应用连接恢复库。后台导出的 `.dat` 可用于支持版本之间的应用数据迁移；导入会覆盖目标站点数据，不能替代数据库备份。

## 升级与旧密码

1. 备份 PostgreSQL，并保留当前镜像标签与 `.env`。
2. 将 `NEWERATV_IMAGE` 改成目标版本，运行 `docker compose pull app` 与 `docker compose up -d --no-build app`；数据库主版本升级应另外规划，不要只改数据库镜像标签。
3. 检查 `/api/server-config`、站长登录和关键业务数据。回滚时，如果目标镜像已经写入新密码格式或改变数据库结构，应同时恢复升级前的数据库备份。

新版只读取 `NEWERATV_USERNAME`、`NEWERATV_PASSWORD`，不读取 `USERNAME`、`PASSWORD` 或更早的前缀。旧明文密码和无版本哈希不能用于登录，不会被自动转换。用环境变量设置的站长账号登录后台，在「用户管理」为受影响账号重设密码；播放记录、收藏和配置不需要清空。需要让升级前的已签发会话失效时，一同轮换 `NEWERATV_PASSWORD`。

含旧密码字段的 `.dat` 会在写库前被拒绝。已有旧版数据库时优先保留数据库，在升级后重置账号密码再导出新版备份。站长密码不随新版备份迁移，恢复后由目标部署的环境变量决定。
