# 拉取镜像并部署 NewEraTV

需要 Docker Engine 和 Docker Compose v2，不需要下载源码或安装 Rust、Node.js。镜像托管于 `ghcr.io/jackieonway/neweratv`。部署前，请从 [版本发布页](https://github.com/jackieonway/neweratv/releases) 获取实际的镜像标签。下文以 v1.3.0 为例。请核对目标标签及镜像摘要后再部署。若发布页尚未列出该版本，先沿用已发布的固定版本。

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
      CALENDAR_BANGUMI: ${CALENDAR_BANGUMI-true}
      CALENDAR_BANGUMI_PROXY: ${CALENDAR_BANGUMI_PROXY-}
      NEWERATV_DLNA_LOCATIONS: ${NEWERATV_DLNA_LOCATIONS-}
      CALENDAR_BILIBILI_ANIME: ${CALENDAR_BILIBILI_ANIME-true}
      CALENDAR_BILIBILI_GUOCHUANG: ${CALENDAR_BILIBILI_GUOCHUANG-true}
      CALENDAR_BANGUMI_DATA: ${CALENDAR_BANGUMI_DATA-false}
      CALENDAR_STATIC_REVIEW: ${CALENDAR_STATIC_REVIEW-}
      TRUSTED_ORIGINS: ${TRUSTED_ORIGINS-}
      TRUSTED_PROXIES: ${TRUSTED_PROXIES-}
      NEWERATV_OWNER_CREDENTIAL_VERSION: ${NEWERATV_OWNER_CREDENTIAL_VERSION:-1}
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
NEWERATV_IMAGE=ghcr.io/jackieonway/neweratv:1.3.0
NEWERATV_PORT=8080
NEWERATV_USERNAME=admin
NEWERATV_PASSWORD='替换为站长密码'
# 反代后的 HTTPS 来源，例如 https://tv.example.com
# TRUSTED_ORIGINS=https://tv.example.com
# 直连应用的反代 IP 或网段；Docker 桥接网关常见为 172.18.0.1，以实际网络为准
# TRUSTED_PROXIES=172.18.0.1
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
      CALENDAR_BANGUMI: ${CALENDAR_BANGUMI-true}
      CALENDAR_BANGUMI_PROXY: ${CALENDAR_BANGUMI_PROXY-}
      NEWERATV_DLNA_LOCATIONS: ${NEWERATV_DLNA_LOCATIONS-}
      CALENDAR_BILIBILI_ANIME: ${CALENDAR_BILIBILI_ANIME-true}
      CALENDAR_BILIBILI_GUOCHUANG: ${CALENDAR_BILIBILI_GUOCHUANG-true}
      CALENDAR_BANGUMI_DATA: ${CALENDAR_BANGUMI_DATA-false}
      CALENDAR_STATIC_REVIEW: ${CALENDAR_STATIC_REVIEW-}
      TRUSTED_ORIGINS: ${TRUSTED_ORIGINS-}
      TRUSTED_PROXIES: ${TRUSTED_PROXIES-}
      NEWERATV_OWNER_CREDENTIAL_VERSION: ${NEWERATV_OWNER_CREDENTIAL_VERSION:-1}
```

对应的 `.env`：

```dotenv
NEWERATV_IMAGE=ghcr.io/jackieonway/neweratv:1.3.0
NEWERATV_PORT=8080
NEWERATV_USERNAME=admin
NEWERATV_PASSWORD='替换为站长密码'
# 反代后的 HTTPS 来源，例如 https://tv.example.com
# TRUSTED_ORIGINS=https://tv.example.com
# 直连应用的反代 IP 或网段；Docker 桥接网关常见为 172.18.0.1，以实际网络为准
# TRUSTED_PROXIES=172.18.0.1
DATABASE_URL='postgres://neweratv:替换为URL编码后的数据库密码@postgres.example.net:5432/neweratv?sslmode=verify-full'
```

- `postgres.example.net` 应替换为容器能解析并访问的真实数据库地址。另一套 Compose 的数据库也可通过共享 Docker 网络访问，但两个服务必须加入同一个网络，并使用服务名或网络别名。
- 用户名或密码中的 `@`、`:`、`/`、`#`、`%` 等字符须按 URL 组件做百分号编码；`.env` 的引号不能替代 URL 编码。
- 远程数据库示例启用了 TLS 证书和主机名校验。数据库证书的主机名须匹配连接地址。使用私有 CA 时，把供应商提供的 CA 证书保存为部署目录的 `postgres-ca.pem`，在 `app.volumes` 添加 `./postgres-ca.pem:/etc/neweratv/postgres-ca.pem:ro`，并在 `app.environment` 添加 `PGSSLROOTCERT: /etc/neweratv/postgres-ca.pem`。

## 播放与投屏

### 点播与跳过设置

打开影片后直接使用站内播放器。v1.2.4 移除了顶部的播放方式选择框，网页自动识别浏览器接管。HLS 片源按原片播放，进度按原片时间记录。

| 播放状态 | 设置入口 |
| --- | --- |
| 站内播放器 | 打开播放器右上角的设置菜单 |
| 网页检测到浏览器接管 | 退出全屏，展开选集上方的「片头片尾设置」 |

1. 在片头结束时点击「设置片头」，在片尾开始时点击「设置片尾」。每次点击都会立即读取进度并保存。片尾按剩余时长计算，例如一集 40 分钟，在第 38 分钟点击会跳过最后 2 分钟。
2. 开启「跳过片头片尾」。要修改时长，调整播放位置后再点一次。面板中的「清除设置」可同时清除两项。

浏览器接管后，网页会等时长有效再恢复观看位置。若浏览器未提供可识别的接管信号，页面可能只显示站内设置。若独立播放器停止回传进度，网站只能保留最后一次收到的位置。

### 电视投屏

- **云端部署**。让手机或电脑与电视连接同一局域网，使用浏览器或系统投屏。站内播放和直播页的投屏面板也会按浏览器支持情况提供 Google Cast、AirPlay 或浏览器投屏。Google Cast 需要安全上下文和可访问的 `www.gstatic.com`。
- **局域网部署**。服务端能访问电视时，开启电视的 DLNA 媒体渲染功能，点击「投屏 → 搜索 DLNA 电视 → 投放当前视频」。所有登录账号共享设备，可暂停或停止其他账号的投放。只向可信设备投放，电视会收到片源地址并直接读取媒体。
- **组播受限**。可在 `.env` 填写 `NEWERATV_DLNA_LOCATIONS=http://192.168.1.50:1234/description.xml`，示例需替换为电视公布的实际描述地址。最多填写 16 个内网 IPv4 HTTP 地址，用英文逗号分隔。配置后只读指定设备，服务器仍需能够直连这些地址。

多实例部署时，将同一设备的 DLNA 发现和控制请求转发到同一实例。应用重启后需重新搜索设备。使用兼容清单接口的客户端需要会话亲和，反向代理应禁用 `/api/playback/manifests/` 的共享缓存。

## 动漫放送配置

首页「新番放送」和动漫页「每日放送」汇总已启用的来源。首页从北京时间当天开始展示本周作品，同一作品只显示一次。部分来源不可用时，其余来源仍可显示。

`1.1.0` 新增以下环境变量。未设置时，Bangumi、B 站番剧和国创三个主来源默认开启；显式写入 `false`、空值或拼写错误都会关闭对应来源。修改后执行 `docker compose up -d --no-build app` 重建应用容器，`docker compose restart app` 不会读取新的环境变量。

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `CALENDAR_BANGUMI` | 开启 | 首页「新番放送」和动漫页的 Bangumi 常规放送，来源 `api.bgm.tv` |
| `CALENDAR_BILIBILI_ANIME` | 开启 | 首页与动漫页的 B 站番剧时间表，来源 `api.bilibili.com` |
| `CALENDAR_BILIBILI_GUOCHUANG` | 开启 | 首页与动漫页的 B 站国创时间表，来源 `api.bilibili.com` |
| `CALENDAR_BANGUMI_DATA` | 关闭 | 可选静态排期推算，开启时还需配置有效的 `CALENDAR_STATIC_REVIEW` |
| `CALENDAR_STATIC_REVIEW` | 空 | 人工核验记录（单行 JSON）；`CALENDAR_BANGUMI_DATA=true` 且记录有效时才会抓取 `cdn.jsdelivr.net` |

上面的 Compose 示例用 `${VAR-true}` / `${VAR-false}` 表达默认值：变量未设置时取默认值，显式留空或写 `false` 都会关闭对应来源。若需要完全禁止日历出站请求，将四个来源开关（含 `CALENDAR_BANGUMI_DATA`）都设为 `false`。

启用 `CALENDAR_BANGUMI_DATA` 前，维护者需对照上游发布确认固定版本、抽查本周排期和站点 ID 模板，下载 `https://cdn.jsdelivr.net/npm/bangumi-data@<固定版本>/dist/data.json` 并对原始 JSON 字节执行 `sha256sum`。将核验依据记录到部署文档后，在 `.env` 中配置单行 JSON（Compose 用单引号包裹）：

```text
{"reviewer":"维护者标识","verified_at":"带偏移时间","upstream":"上游发行号","version":"相同的三段数字版本","sha256":"64位小写摘要","week_start":"适用周的周一 YYYY-MM-DD"}
```

确认后设置 `CALENDAR_BANGUMI_DATA=true` 并重建容器。应用每 12 小时检查一次静态包，60 秒超时，拒绝压缩传输和超过 32 MiB 的响应；`verified_at` 满 12 小时标旧、满 72 小时或跨周后不再有效。

从 v1.2.2 起，可在 `.env` 设置 `CALENDAR_BANGUMI_PROXY`，填写容器可访问的 HTTP(S) 代理地址。日历和官方封面共用此代理，留空时服务端直连。服务端抓取失败且无新鲜数据时，浏览器可尝试直连 `api.bgm.tv` 补抓排期。站长和管理员回传的排期全站可见，其他用户的回传仅本人可见。关闭 `CALENDAR_BANGUMI` 可停止该来源的日历抓取与补抓。

浏览器重试官方封面时会直连 `lain.bgm.tv`。浏览器直连会向目标站点提供客户端 IP，受网络和跨域策略限制。若使用内容安全策略，为补抓放行 `connect-src https://api.bgm.tv`，为封面重试放行 `img-src https://lain.bgm.tv`。

应用容器需能访问 `api.bgm.tv`、`api.bilibili.com`、`cdn.jsdelivr.net`（开启静态推算时）、`api.github.com`（版本检查）以及已配置的视频源、直播源和 EPG。日历刷新客户端不读取 `HTTP_PROXY` / `HTTPS_PROXY`。使用反向代理或 CDN 时，不要共享缓存 `/api/bangumi/calendar` 和 `/api/anime/calendar`；应用对这两个接口返回 `Cache-Control: private, no-store`。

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

## 页面加载与排查

点播页在播放区内加载详情和片源，管理后台先显示标题栏和返回入口。配置加载完成后，页面按账号权限显示菜单和表单。

| 现象 | 处理方式 |
| --- | --- |
| 暂时无法获取播放源 | 在播放区点击「重试」。多次失败时检查视频源及服务端网络 |
| 后台配置加载失败 | 在后台点击「重试」。若提示权限变化，核对当前账号的管理权限 |
| 更新后提示「页面暂时无法打开」 | 点击「重新加载」或「返回首页」。检查反向代理是否缓存了旧的入口 HTML，以及多实例是否提供同一版静态资源 |

载入 v1.3.0 后，在线打开点播、直播或后台时，如遇可识别的脚本或样式加载错误，网页会尝试自动重载一次并保留当前地址。反向代理和 CDN 应允许入口 HTML 重新验证，保留缺失资源的 404 响应和 `Cache-Control: no-store`。仅对带内容哈希的静态资源使用长期缓存。

## 反向代理与登录设备 IP

应用只提供 HTTP。公网部署应由前置反代终止 TLS，并正确设置转发头：

| 变量 / 请求头 | 作用 |
| --- | --- |
| `TRUSTED_ORIGINS` | 反代后对外地址与容器 `Host` 不一致时，填写精确的 `https://域名`，用于登录、注册、退出等状态变更接口的 Origin 校验 |
| `TRUSTED_PROXIES` | 直连应用的反代 IP 或 IPv4 CIDR。只有直连对端命中此列表，后端才信任 `X-Forwarded-Proto` 和 `X-Forwarded-For` |
| `X-Forwarded-Proto` | 反代设置为 `https`，登录 cookie 才会追加 `Secure` |
| `X-Forwarded-For` | 由最外层可信代理写入真实客户端 IP；应用只取首段。不要让客户端入站头直接成为首段 |

Nginx 示例：

```nginx
proxy_set_header Host $host;
proxy_set_header X-Forwarded-Proto $scheme;
proxy_set_header X-Forwarded-For $remote_addr;
```

`TRUSTED_PROXIES` 填的是**直连应用容器的代理地址**，不是客户端公网 IP：

- 宿主机 Nginx 通过 `127.0.0.1:8080` 转发到 Docker 发布端口时，通常是 Docker 网桥网关，例如 `172.18.0.1`；可用 `docker network inspect <项目名>_default -f '{{range .IPAM.Config}}{{.Gateway}}{{end}}'` 查看；
- 反代容器与应用在同一 Docker 网络时，填反代容器 IP 或其网段；
- 经 CDN、frp 或多层代理时，确认最外层把真实客户端 IP 写入 trusted 层可读取的请求头，并由可信反代覆盖 `X-Forwarded-For`。

未配置 `TRUSTED_PROXIES` 时，后端忽略上述转发头，登录设备列表会显示 Docker 网关等直连地址（例如 `172.18.0.1`），而不是真实客户端 IP。修改配置后执行 `docker compose up -d --no-build app` 重建应用容器；`docker compose restart app` 不会读取新变量。已有会话记录不会回填 IP，重新登录后生成的新记录才会使用新配置。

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

## 升级、恢复与回滚

### 从 v1.2.4 升级到 v1.3.0

**不兼容变更**　服务端 v1.3.0 要求提交播放进度、观看历史和收藏时携带版本。旧网页和客户端 v1.0.1 及更早版本只能读取这些资料，保存、删除和清空会失败（HTTP 428）。客户端 v1.1.0 连接旧服务端时仍缺少并发写入保护。

| 服务端 | 网页或原生客户端 | 播放进度、观看历史和收藏 |
| --- | --- | --- |
| v1.3.0 | 新版网页或客户端 v1.1.0 | 支持版本校验。两台设备同时改同一条时，先保存的操作生效，过期请求返回 HTTP 409。 |
| v1.3.0 | 未刷新的旧网页或客户端 v1.0.1 及更早版本 | 仍可读取，保存、删除和清空会因缺少版本返回 HTTP 428。本机显示的变化可能尚未同步。 |
| v1.2.4 及更早版本 | 客户端 v1.1.0 | 旧服务端不校验版本，其他设备仍可能覆盖进度或恢复已删除的记录。 |

1. 在[服务端发布页](https://github.com/jackieonway/neweratv/releases)和[客户端发布页](https://github.com/jackieonway/neweratv-client/releases)确认两个目标版本均可用。让用户先联网同步，确认重要资料已保存。备份数据库和部署配置，记录旧镜像摘要，保留数据卷。
2. 将 `.env` 中的 `NEWERATV_IMAGE` 改为 `ghcr.io/jackieonway/neweratv:1.3.0`。反向代理须保留请求和响应中的 `X-Personal-Version`，禁止共享缓存个人资料。停止所有旧应用实例后再启动新版本，首次启动自动执行数据库迁移 007，无需新增环境变量。

   ```sh
   docker compose config --quiet
   docker compose pull app
   docker compose stop app
   docker compose up -d --no-build --no-deps app
   docker compose ps app
   curl -fsS "http://$(docker compose port app 8080)/api/server-config"
   ```

3. 确认 `Version` 为 `1.3.0`，刷新旧网页并升级各端。用两台设备验证进度、收藏和删除。出现 409 时重新读取最新资料，避免直接重发旧内容。已升级仍出现 428 时检查代理和页面缓存。旧登录记录缺少设备平台，重新登录后才会显示。
4. 回退前停止写入并另做备份，按原摘要恢复旧应用。旧版可保留新增表，但不再校验版本。若旧版已写入或恢复过数据库快照，再次升级前需停写并废弃旧资料版本，避免复用历史版本号。恢复旧备份会丢失备份后的变更。

### 从 v1.2.3 升级到 v1.2.4

本次升级无需新增环境变量或数据库迁移。网页已移除手动切换「浏览器播放」和「HLS 兼容」的入口。此前使用裁剪清单的用户，请在升级前确认常用浏览器支持网页跳转和进度回传。

1. 备份数据库和部署配置，记录当前镜像标签及摘要。保留原数据卷。
2. 在[版本发布页](https://github.com/jackieonway/neweratv/releases)确认 v1.2.4 已发布后，将 `.env` 中的 `NEWERATV_IMAGE` 设为 `ghcr.io/jackieonway/neweratv:1.2.4`。在部署目录仅更新应用容器。

   ```sh
   docker compose config --quiet
   docker compose pull app
   docker compose up -d --no-build --no-deps app
   docker compose ps app
   curl -fsS "http://$(docker compose port app 8080)/api/server-config"
   ```

3. 确认 `Version` 为 `1.2.4`，刷新已打开的标签页以载入新版入口。打开一集有观看记录的视频，检查续播和跳过设置，再进入管理后台检查配置。
4. 如需回滚，将 `NEWERATV_IMAGE` 改回原固定标签或摘要，重复第 2 步的命令，刷新页面并核对版本和观看记录。

### 从 v1.2.2 升级到 v1.2.3

本次更新无需新增环境变量或数据库迁移。保留现有 PostgreSQL 和数据卷。

1. 备份数据库和部署配置，记录当前镜像标签及摘要。在[版本发布页](https://github.com/jackieonway/neweratv/releases)确认 v1.2.3 已发布，再将 `.env` 中的 `NEWERATV_IMAGE` 设为 `ghcr.io/jackieonway/neweratv:1.2.3`。
2. 在部署目录执行以下命令，仅更新应用容器。

   ```sh
   docker compose config --quiet
   docker compose pull app
   docker compose up -d --no-build --no-deps app
   docker compose ps app
   curl -fsS "http://$(docker compose port app 8080)/api/server-config"
   ```

3. 确认 `Version` 为 `1.2.3` 后刷新播放页。打开有历史记录的剧集，检查续播位置和片头片尾设置。
4. 如需回滚，将 `NEWERATV_IMAGE` 改回原来的固定标签或摘要，重复第 2 步并确认版本。无需删除数据库卷。

### 从 v1.2.1 升级到 v1.2.2

1. 备份数据库和部署配置，保留原数据卷。应用启动时会创建 `browser_calendar` 表，数据库账号需要建表权限。
2. 在发布页核对镜像标签和摘要，将 `.env` 中的 `NEWERATV_IMAGE` 改为 `ghcr.io/jackieonway/neweratv:1.2.2`。无新增必填项。使用可选代理或电视地址时，将上方示例中对应的环境变量也加入 `app.environment`。
3. 在部署目录执行以下命令。

   ```sh
   docker compose config --quiet
   docker compose pull app
   docker compose up -d --no-build --no-deps app
   docker compose logs --tail=100 app
   ```

4. 核对 `/api/server-config` 版本，刷新浏览器并检查播放记录、跳过设置、换集、日历和投屏。部署在共享网络时留意所有登录账号均可控制服务端发现的电视。

### 从 v1.2.0 升级到 v1.2.1

本次升级无需新增配置。原有日历来源开关继续生效，已关闭的来源不会自动开启。

1. 备份数据库和部署目录，保留原数据卷。将 `.env` 中的 `NEWERATV_IMAGE` 设为 `ghcr.io/jackieonway/neweratv:1.2.1`。
2. 在部署目录执行以下命令，仅更新应用容器。

   ```sh
   docker compose config --quiet
   docker compose pull app
   docker compose up -d --no-build --no-deps app
   docker compose ps
   docker compose logs --tail=100 app
   ```

3. 确认 `/api/server-config` 显示新版本。登录后检查播放记录、收藏、首页新番放送、动漫页和顶部账号菜单。手机和平板仍可使用底部「我的」入口。

### 从 v1.1.0 升级到 v1.2.0

1. **备份** PostgreSQL 和部署目录的 `.env`，记录原镜像标签，保留原数据库卷。不在此步骤升级 PostgreSQL 主版本。
2. **更新配置**：按[反向代理说明](#反向代理与登录设备-ip)核对 `TRUSTED_ORIGINS` 和 `TRUSTED_PROXIES`。生产保持旧 Cookie 兑换关闭：确保应用容器没有 `NEWERATV_MIGRATION_DEADLINE` 环境变量。通知用户升级后需重新登录。
3. **升级应用**：将 `NEWERATV_IMAGE` 改成已发布的 `ghcr.io/jackieonway/neweratv:1.2.0`，执行 `docker compose pull app`。停止旧应用（`docker compose stop app`），再执行 `docker compose up -d --no-build app`。新应用使用原数据库，启动时自动运行会话和个人偏好迁移；确认应用数据库账号有建表、建索引和修改现有表的权限。
4. **验收**：检查应用日志、`/api/server-config` 返回的版本、站长重新登录、「我的 → 账号与会话」以及原有业务数据；通过公网 HTTPS 部署时，另检查登录 Cookie 的 `Secure` 属性和设备 IP。

轮换站长密码时，一并递增 `NEWERATV_OWNER_CREDENTIAL_VERSION`（默认 `1`），并重建应用容器。多实例应协调使用同一版本；过渡期仍使用旧版本的实例会拒绝站长认证。

### 恢复 v1.2.x 的数据库快照

全量快照会恢复会话记录。**恢复后先保持应用流量隔离**，确认所有实例的旧 Cookie 兑换关闭，再对恢复出的目标库执行：

```sql
BEGIN;
UPDATE auth_sessions SET revoked_at = NOW() WHERE revoked_at IS NULL;
UPDATE auth_migration_window SET enabled = false;
COMMIT;
```

检查快照中原有的访问 Cookie 和刷新 Cookie 都被拒绝、重新登录成功后，再开放流量。后台加密 `.dat` 是应用数据导出，不包含会话凭据。

### 回滚边界与更早版本升级

- **不要直接回滚到会接受旧 `auth` Cookie 的镜像。** 撤销 v1.2.0 会话或恢复旧数据库备份并不能阻止旧镜像接受旧凭据。确需回滚时，须先在隔离环境确认旧认证会被拒绝；无法确认时优先前向修复。
- 更早版本升级时，应用也会自动补齐日历增量迁移。已有 `.env` 中的 `CALENDAR_*=false` 或空值会继续关闭对应来源。
- 站长账号仍使用 `NEWERATV_USERNAME` 和 `NEWERATV_PASSWORD`。不支持旧明文密码和无版本哈希，受影响的账号由站长在后台重置密码；无需清空播放记录、收藏或配置。站长密码不随 `.dat` 导出，含不支持密码格式的备份会在写库前被拒绝。
