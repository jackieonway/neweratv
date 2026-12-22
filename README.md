# NewEraTV · 破晓

**光起，故事开场。**

NewEraTV 是一个自托管的媒体聚合与直播应用。应用以单个 Docker 容器提供前端和 API，使用独立的 PostgreSQL 持久化站点配置、账号和播放记录。版本与镜像以发布页为准；已在用 `v1.1.0` 的用户可查看[升至 v1.2.0 的步骤](DEPLOY.md#从-v110-升级到-v120)。

| 去哪里 | 获取什么 |
| --- | --- |
| [部署指南](DEPLOY.md) | Docker Compose 示例、自带或外接 PostgreSQL、备份、升级与回滚 |
| [版本与更新日志](https://github.com/jackieonway/neweratv/releases) | 每个发布版本的变更、镜像标签和 digest |

镜像地址：`ghcr.io/jackieonway/neweratv`，发布目标架构为 `linux/amd64` 和 `linux/arm64`。请以版本发布页公布的镜像为准；如果发布页还没有版本，请等首个镜像发布后再部署。

本仓库是部署和版本公告入口。运行 NewEraTV 不需要检出源码或在本机安装 Rust、Node.js。

感谢 [LunaTV（MoonTV）](https://github.com/MoonTechLab/LunaTV) 项目提供的交互参考。
