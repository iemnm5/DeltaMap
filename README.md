# 3 分钟上手 OpenShelf 插件模板

用这个模板创建一个 Assetto Corsa（神力科莎）CSP 0.3.x Lua 应用。示例窗口里有一个计数器，点击「点一下」就能检查脚本是否加载成功。建议使用 CSP 0.3.1 build 4302 或更新的 0.3.x 版本。

## 1. 创建仓库并改名

点击 **[Use this template](https://github.com/AssettoCN/openshelf-app-template/generate)** → **Create a new repository**，选 Public，给新仓库取名，例如 `my-lap-tool`。把新仓库克隆到本地，进入仓库根目录。

选一个唯一的插件标识（app id），长度为 2–64 个字符，以小写字母或数字开头，只用小写字母、数字、短横线或下划线。以下示例使用 `my-lap-tool`。

| 位置 | 需要改什么 |
| --- | --- |
| 根目录 | 把 `openshelf_template.lua` 改名为 `my-lap-tool.lua`。保留 `function script.windowMain(dt)` 入口，其他 Lua 模块放在 `lib/` 等子目录。 |
| `manifest.ini` 的 `[ABOUT]` | 把 `NAME`、`AUTHOR`、`DESCRIPTION` 改为插件名、作者和一句话介绍。首次发布保留 `VERSION = 1.0.0`。 |
| `manifest.ini` 的 `[WINDOW_...]` | 把 `ID` 改成 `my-lap-tool`，`NAME` 改成窗口标题。保留 `FUNCTION_MAIN = windowMain` 和 `ICON = icon.png`。 |
| `icon.png` | 换成自己的方形 PNG，边长 64–512 像素，文件不超过 256 KB。 |

在游戏根目录下建 `apps/lua/my-lap-tool/`，放入 `manifest.ini`、`my-lap-tool.lua`、`icon.png`、`LICENSE` 及资源。进入赛道，从右侧应用栏打开窗口。**主脚本名（去掉扩展名）、模板窗口 ID、安装目录名和投稿标识要一致。**

## 2. 推送标签，自动打包

确认新仓库已启用 GitHub Actions，保存改动后在仓库根目录执行以下命令。

```sh
git add .
git commit -m "完成第一个插件"
git push
git tag v1.0.0
git push origin v1.0.0
```

打开 Actions →「发布 OpenShelf 插件」。成功后到 Releases 查看 `my-lap-tool-v1.0.0.zip` 和 `SHA256SUMS.txt`（含 SHA-256 和字节数）。下载 ZIP 解压到游戏根目录，确认文件直接位于 `apps/lua/my-lap-tool/`。

- 每次更新先改 `VERSION`，再推送对应的新标签，例如 `1.0.1` 对应 `v1.0.1`。
- 工作流打包已跟踪的应用文件，排除根目录的 `.github/`、`README.md`、`NOTICE.md`、`.gitignore`。只提交要随应用分发的资源，保留 [MIT 许可](LICENSE)。
- 一个 Release 只放一个 ZIP。GitHub 自动提供的 Source code 不是安装包。

## 3. 到商店投稿

1. 用 GitHub 登录 [OpenShelf 投稿页](https://openshelf.acmods.cn/author/new)，按提示授权 GitHub App 读取新仓库。选择发布空间和仓库，展开「高级选项」，填入发布标签 `v1.0.0`，点击「解析选中仓库」。
2. 确认插件标识是 `my-lap-tool`，核对图标、名称、作者、简介和版本。主分类六选一，分别为仪表与 HUD、驾驶辅助、圈速与遥测、摄影与画面、车辆与调校、实用工具。
3. 开源协议填 `MIT`。可填搜索关键词（tags），例如 `lap-time, hud`。提交后在作者工作台查看静态扫描和审核进度。

请投稿自己的插件，保留模板仓用于学习和验证。
