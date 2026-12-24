<p align="center"><img src="docs/icon.png" width="88" alt="Lumi 图标"></p>
<h1 align="center">Lumi Image Studio</h1>
<p align="center">桌面图像生成工具 · 自定义 OpenAI 兼容接口 · 文生图与多图参考</p>

## 下载

[macOS 14+ · Apple 芯片 DMG](https://github.com/ZongkiLok/Lumi-Image-Studio/releases/latest/download/Lumi-macOS-arm64.dmg)　|　[Windows 10/11 · x64 EXE](https://github.com/ZongkiLok/Lumi-Image-Studio/releases/latest/download/Lumi-Windows-x64.exe)　|　[版本说明及校验值](https://github.com/ZongkiLok/Lumi-Image-Studio/releases/latest)

Mac 打开 DMG 后将应用拖入「应用程序」。Windows 下载单文件 EXE 后直接运行。Mac 版为本机签名，未经 Apple 公证。Windows 版未做代码签名。系统可能提示无法验证开发者。

![macOS 版主界面，左侧填写提示词，右侧预览图片](docs/studio.png)

## 连接自己的 API

应用没有预设服务商、密钥或付费账号。请先确认服务支持 Bearer 认证和 OpenAI 兼容的图像接口。

1. Mac 按 **⌘ ,** 打开设置，Windows 在主窗口左上方配置。
2. 填写服务商提供的 HTTPS Base URL 和 API Key。地址示例为 `https://example.com/v1`，请替换整个示例。请勿在地址中填写密钥或追加图像接口路径。
3. Mac 将模型 ID 留空即可获取模型列表，也可填写指定 ID 后直接保存。Windows 点击「获取模型」或输入模型 ID，再点「保存配置」。请选用支持生图的模型。手动填写时不会预先验证模型权限。
4. 输入提示词，按需选择最多 8 张参考图，每张小于 30 MB。两端均支持 PNG、JPEG。点击「生成图片」后，结果自动保存为 PNG。

Mac 支持拖入参考图、**⌘ Return** 生成、**⌘ S** 另存和最近生成记录。Windows 可点击「打开图片文件夹」查看历史，直接在尺寸框输入自定义宽高。默认输出目录为用户主目录下的 `Pictures/Lumi Image Studio`。

## 怎么选尺寸

| 用途 | 像素或比例 |
| --- | --- |
| 自动（默认） | 发送 `auto`，由模型决定 |
| 头像、方形插画 | 1K 1024×1024、2K 2048×2048 |
| 16:9 显示器 | 全高清 1920×1080、QHD 2560×1440、4K UHD 3840×2160 |
| 16:10 显示器 | 1920×1200、2560×1600 |
| 横向或竖向海报 | 1536×1024、1024×1536、1080×1920 |
| 自定义 | 输入宽×高，如 `2560x1080`，每边 64 到 4096 像素 |

制作壁纸时按屏幕原生分辨率选择。同样是 27 英寸的屏幕，分辨率可能是 QHD 或 4K。模型支持的尺寸各有不同，实际输出以预览区为准。

## 数据与费用

配置由 macOS 钥匙串或 Windows 凭据管理器保存。获取模型会请求 `GET /models`。生成图片时，提示词和参数会发送到配置的服务，文生图使用 `POST /images/generations`，带参考图时通过 `POST /images/edits` 上传图片。支持 Base64 或 HTTPS 图片链接。请只连接可信的服务，调用费用和数据保留规则由该服务决定。

## 从源码构建

Mac 需要 Swift 5.9 或更新版本的 Xcode 命令行工具。在仓库根目录运行 `./script/build_and_run.sh`。

Windows 客户端使用 Go 和 Walk。在安装 Go 1.26.5 或更新版本后，用 PowerShell 执行以下命令。

```powershell
cd Windows
go run github.com/akavel/rsrc@v0.10.2 -arch amd64 -manifest Lumi.manifest -ico Lumi.ico -o lumi_windows_amd64.syso
$env:GOARCH = "amd64"
go build -trimpath -ldflags="-s -w -H=windowsgui" -o Lumi-Windows-x64.exe .
```

[Windows 第三方组件许可](Windows/NOTICE.txt)
