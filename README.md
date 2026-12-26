# NewEraTV · 破晓

**光起，故事开场。**

NewEraTV 是一个自托管的媒体聚合与直播应用。应用以单个 Docker 容器提供前端和 API，使用独立的 PostgreSQL 持久化站点配置、账号和播放记录。

v1.2.3 修复了部分手机浏览器接管视频后丢失续播位置的问题。接管后可在选集上方按当前进度设置片头和片尾。已有实例可按[升级指南](DEPLOY.md#升级恢复与回滚)选择对应版本的步骤。

| 去哪里 | 获取什么 |
| --- | --- |
| [部署指南](DEPLOY.md) | Docker Compose 示例、自带或外接 PostgreSQL、备份、升级与回滚 |
| [播放与投屏](DEPLOY.md#播放与投屏) | 选择播放方式、设置片头片尾、区分云端与局域网投屏 |
| [版本与更新日志](https://github.com/jackieonway/neweratv/releases) | 每个发布版本的变更、镜像标签和 digest |

部署示例使用 `ghcr.io/jackieonway/neweratv:1.2.3`。部署前请在发布页确认目标版本、平台（`linux/amd64` 或 `linux/arm64`）和镜像摘要。如果目标版本尚未发布，请沿用当前已发布的镜像。

本仓库是部署和版本公告入口。运行 NewEraTV 不需要检出源码或在本机安装 Rust、Node.js。

感谢 [LunaTV（MoonTV）](https://github.com/MoonTechLab/LunaTV) 项目提供的交互参考。
