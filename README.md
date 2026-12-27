# NewEraTV · 破晓

**光起，故事开场。**

NewEraTV 是一个自托管的媒体聚合与直播应用。应用以单个 Docker 容器提供前端和 API，使用独立的 PostgreSQL 持久化站点配置、账号和播放记录。

v1.2.4 改为自动识别浏览器接管。点播页在播放区内加载影片，管理后台先显示标题栏和返回入口。更新后遇到失效的页面资源时，网页会尝试自动恢复。

已有实例请按[升级指南](DEPLOY.md#升级恢复与回滚)更新应用容器。首次升级后请刷新已打开的标签页。

| 去哪里 | 获取什么 |
| --- | --- |
| [部署指南](DEPLOY.md) | Docker Compose 示例、自带或外接 PostgreSQL、备份、升级与回滚 |
| [播放与投屏](DEPLOY.md#播放与投屏) | 浏览器接管、片头片尾设置、云端与局域网投屏 |
| [页面加载与排查](DEPLOY.md#页面加载与排查) | 处理资源失效和片源请求失败 |
| [版本与更新日志](https://github.com/jackieonway/neweratv/releases) | 每个发布版本的变更、镜像标签和 digest |

部署示例使用 `ghcr.io/jackieonway/neweratv:1.2.4`。部署前请在发布页确认目标版本、平台（`linux/amd64` 或 `linux/arm64`）和镜像摘要。如果目标版本尚未发布，请沿用当前已发布的镜像。

本仓库是部署和版本公告入口。运行 NewEraTV 不需要检出源码或在本机安装 Rust、Node.js。

感谢 [LunaTV（MoonTV）](https://github.com/MoonTechLab/LunaTV) 项目提供的交互参考。
