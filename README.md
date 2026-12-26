# iOS AppGroup 签名工具

一个 Windows 上的通用 IPA 签名与安装前端，基础操作体验对齐 Cydia Impactor：打开一个窗口，管理 Apple ID、导入任意 IPA、选择设备，然后点击 **Start**。

本项目不是 GestaltX 或其他某个 App 的专用安装器，也不依赖 AltServer 托盘菜单。

## 重点功能

- **自动获取并保留 App Group**：读取 IPA 主程序现有签名中的 `com.apple.security.application-groups`，在你的 Apple 开发者账号下注册对应组，把组挂到 App ID，再生成包含这些权限的描述文件并签名。
- **便利的单窗口操作**：Apple ID、密码、IPA、UDID、双重认证和进度日志都在同一个窗口中。
- **任意 IPA**：不绑定特定 Bundle ID 或应用名称。
- **保留扩展**：可选择保留应用扩展，并为扩展分别申请 App ID 和描述文件。
- **纯脚本后台**：只调用 iPASide Engine 命令行，不使用 UIAutomation、模拟鼠标、模拟键盘、窗口坐标或 AltServer 托盘。
- **完整开源**：前端 PowerShell 源码、启动器和说明全部公开；后端同样采用 MIT 开源项目，不分发来源不明的闭源签名内核。

## App Group 到底从哪里来

**P12 文件只包含证书和私钥，不包含 App Group 权限。** 能否使用 App Group，由以下几项共同决定：

1. IPA 原签名里声明了哪些 `group…` 标识；
2. 这些组是否已在你的 Apple 开发者账号下注册；
3. App Group 能力是否已挂到对应 App ID；
4. 新描述文件是否包含这些组；
5. 最终 Mach-O 的 entitlements 是否与新描述文件一致。

本工具把这套流程交给 iPASide Engine 自动完成。若原组名已被其他开发者团队占用，后端会按你的 Team ID 改写为团队可用的组名，再让描述文件和最终签名保持一致。

## 使用方法

1. 安装 Apple Devices 或 iTunes，使 Windows 能识别 iPhone/iPad。
2. 双击 `启动签名工具.cmd`；首次运行会下载官方 iPASide 安装包，校验 SHA-256 后静默安装命令行引擎。
3. 手机插线、解锁并信任电脑。
4. 输入 Apple ID 邮箱和密码，导入 IPA，确认 UDID。
5. 点击 **Start — 签名并安装**。
6. 苹果要求双重认证时，在同一窗口输入 6 位验证码。

密码只通过子进程环境变量交给后端，不出现在命令行、设置文件或日志中，也不会写入 Git。登录成功后，iPASide 只保存后续签名所需的会话信息。已经登录过时密码可留空。

## 免费账号限制

- 签名通常 7 天到期，需要重新签名。
- 每台设备通常最多同时安装 3 个免费签名 App。
- 每周约有 10 个 App ID 配额；保留扩展会消耗更多配额。
- iOS 16 及以上通常需要开启开发者模式，并在“设置 → 通用 → VPN 与设备管理”中信任开发者。

## 后端与 503 修复

当前后端为 **iPASide Engine 1.2.21 或更新版本**：

- 上游：<https://github.com/pwnapplehat/iPASide>
- 官方发布：<https://github.com/pwnapplehat/iPASide/releases/tag/v1.2.21>
- Windows 安装包 SHA-256：`141DAC134BFB62A60B1A76902617165026B58C68D7B081DF5EC1F468E09833C0`

早期 `plumesign 2.7.3` 会在密码校验前被苹果 GSA 返回 HTTP 503。iPASide 1.2.21 使用一致的现代 Mac 客户端身份、补齐 GSA 请求头，并在多个 anisette 服务之间自动轮换；本工具不再通过“伪装点击”绕过问题，而是直接更换修复过登录协议的脚本后端。

## 本地文件与隐私

- 后端：`%LOCALAPPDATA%\Programs\iPASide`
- 设置和日志：`%LOCALAPPDATA%\iOSAppGroupSigner`
- `settings.cfg` 只保存邮箱、IPA 路径和 UDID，不保存密码。
- 日志、设置、IPA、证书和安装包均已加入 `.gitignore`，不应上传公开仓库。

## 从源码运行

需要 Windows PowerShell 5.1 或更新版本：

```powershell
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File .\Signer.ps1
```

中文脚本必须保存为带 BOM 的 UTF-8；推荐直接使用 `启动签名工具.cmd`，它会自动规范编码。

## 许可证

本前端以 MIT 许可证发布。iPASide Engine 同样采用 MIT 许可证；其源码、依赖和许可证归各自作者所有。Apple、iPhone、iOS 是 Apple Inc. 的商标，本项目与 Apple 无隶属关系。
