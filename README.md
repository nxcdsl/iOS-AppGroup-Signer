# iOS AppGroup Signer

**用免费 Apple ID 给 IPA 签名，并且保住 App Group 权限。**

Windows 上的一个图形化小工具：点一下「开始签名」，它会自动打开 AltServer 藏在托盘里的
`Sideload .ipa…` 菜单、帮你选好 IPA、把路径填进文件对话框，剩下的 Apple ID 密码和
验证码由你亲自在 AltServer 的窗口里输入。

- **App Group 会保留**：GestaltX、带分享扩展/小组件的 App 都能用
- **图形化操作**：不用记快捷键，不用翻托盘菜单，双击桌面图标即可
- **完整开源**：MIT 协议，全部源码就一个 `Signer.ps1`，没有混淆、没有联网上传
- **不碰你的账号**：Apple ID、密码、验证码全部只在 AltServer 自己的窗口里输入，本工具不收集、不保存

---

## 为什么需要它

用免费 Apple ID 侧载 IPA 时，不同工具对 **App Group（应用组）** 的处理完全不一样：

| 工具 | App Group | 说明 |
| --- | --- | --- |
| Sideloadly | ❌ 直接丢掉 | 只申请最小权限的 App ID，不带应用组能力 |
| Cydia Impactor | ❌ 已失效 | 登录请求太旧，被苹果服务器拒绝（503），项目长期无人维护 |
| **AltServer / AltStore** | ✅ 自动申请 | 会把应用组改写成「原名 + 你的 Team ID」并注册到你的账号下 |
| Xcode（需要 Mac） | ✅ 自动申请 | 原理相同 |

所以会出现一个反直觉的现象：**一个 2023 年的老工具（AltServer）反而能解决新工具解决不了的问题。**
原因不在"新旧"，而在于**它调用的是苹果哪一套接口**——详见下文「实现原理」。

## App Group 是怎么拿到的

App Group 权限不在证书（.p12）里，而在**描述文件（.mobileprovision）**里。要让它生效，需要三件事同时成立：

1. 这个应用组在你的开发者账号下**注册成功**
2. 你的 App ID 开通了 **App Groups 能力**
3. 生成的描述文件里写入了 `com.apple.security.application-groups` 这个键和组名

苹果规定应用组名字**全局唯一**。原作者注册的 `group.com.huami.gestultx` 你注册不到，
所以 AltServer 的做法是：

```
原组名:  group.com.huami.gestultx
改写后:  group.com.huami.gestultx.H22SV8FYWR      ← 后缀是你的 Team ID
```

它拿这个新名字去你的账号下注册，再写进描述文件。而 GestaltX 这类 App 在运行时
会**自己读取签名里实际存在的应用组**（官方说明里写得很清楚），所以组名变了照样能用。

## 使用方法

### 准备

1. **AltServer**（必须 1.8.1 或更高版本）：到 <https://altstore.io> 下载 Windows 版并安装
2. **iTunes**：从苹果官网下载（不要用微软商店版），装完重启一次电脑
3. 一台 iPhone + 一根能传数据的线
4. 一个 Apple ID（建议用小号，主号有被风控的风险）

### 开工

1. 手机插上电脑，**解锁**，弹出「要信任此电脑吗」就点「信任」并输入锁屏密码
2. **关掉手机上的 VPN / 代理**（Shadowrocket、小火箭等）。开着的话电脑连不上手机
3. 双击桌面的「iOS AppGroup Signer」，点「浏览…」选好 IPA，再点「开始签名」
4. AltServer 会弹窗要 Apple ID 和密码 —— **直接在它的窗口里输入**
5. 手机上弹出验证码，填进电脑的窗口
6. 看到 `Installation Succeeded` 就装好了

### 装完还要做两步

- 手机：设置 → 通用 → VPN 与设备管理 → 点你的 Apple ID → **信任**
- 手机：设置 → 隐私与安全性 → **开发者模式** → 打开 → 重启

## 常见问题

**Q：AltServer 报 `WinHttpReceiveResponse: 12002 / 12152`？**
A：AltServer 版本太旧，升级到 1.8.1 以上。

**Q：提示没有连接的设备 / 找不到手机？**
A：手机没解锁、没点「信任」，或者手机上开着 VPN/代理。关掉代理再插一次。

**Q：装好了但打开提示「没有可用的 App Group」？**
A：说明这个 IPA 本身没有声明 App Group。用 `ldid` 把权限写进去再签（见下），
或者确认你签的是带应用组声明的版本（GestaltX 1.2.4 已自带，无需处理）。

**Q：7 天后打不开了？**
A：免费 Apple ID 签的 App 只有 7 天有效期，重新签一次即可。

**Q：免费账号有什么限制？**
A：同时最多 3 个侧载应用；每 7 天最多注册 10 个 App ID（带扩展的 App 会占用 2 个）。

### 给没有声明应用组的 IPA 补权限（可选）

只有当 App 提示「没有可用的 App Group」时才需要。Windows 上用 [ldid](https://github.com/ProcursusTeam/ldid/releases)：

```powershell
# 1. 解压 IPA，在解压目录里生成权限文件
[IO.File]::WriteAllLines("$PWD\ents.plist", @(
  '<?xml version="1.0" encoding="UTF-8"?>',
  '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">',
  '<plist version="1.0"><dict>',
  '<key>com.apple.security.application-groups</key><array><string>group.com.example.app</string></array>',
  '</dict></plist>'))

# 2. 先处理扩展，再处理主程序
.\ldid.exe "-Sents.plist" "Payload\YourApp.app\PlugIns\YourExt.appex\YourExt"
.\ldid.exe "-Sents.plist" "Payload\YourApp.app\YourApp"

# 3. 重新打包：右键 Payload 文件夹 → 压缩为 ZIP → 改名为 .ipa
```

## 实现原理

### 这个工具做了什么

它本身**不做签名**，签名是 AltServer 做的。它只做三件"人手容易点错"的事：

1. `Win + B` 把键盘焦点送到任务栏托盘，再用 UI Automation 读出「显示隐藏的图标」按钮的坐标
2. 按住 `Shift` 左键点击 AltServer 的菱形图标 —— **按住 Shift 才会出现 `Sideload .ipa…` 这一项**，
   直接右键是看不到的
3. 用 UI Automation 找到菜单项并触发，再把 IPA 路径填进文件对话框

全部源码只有一个 `Signer.ps1`，可以直接用记事本打开看，没有混淆、没有二次打包、没有网络上传。

### 为什么"老工具反而能解决新问题"

很多人以为工具越新越强，其实关键在于**它走的是苹果哪一套接口**：

- **Sideloadly**：登录流程是新的，但它只向苹果申请"最小权限"的 App ID，
  从不申请 App Groups 这类能力，所以签出来的包天生没有应用组
- **Cydia Impactor**：走的是很老的登录协议，苹果后来收紧了校验，
  它发出的请求直接被服务器拒绝（503）。它不是"坏了"，是"没人跟着苹果改"
- **AltServer**：登录流程虽然老，但它用的是 Xcode 同款的
  `developerservices2.apple.com` 那套**开发者服务接口**。这套接口至今仍在服务，
  而且支持能力（capabilities）的注册 —— 包括 App Groups、Keychain Sharing 等

换句话说：**不是内核换了，是"走的门"不一样。**
Sideloadly 走的是"只发证书"的窄门，AltServer 走的是 Xcode 那条能登记能力的宽门。
苹果一直留着这条宽门，所以一个 2023 年的工具今天依然能办成 2026 年的事。

## 开源协议

MIT License，见 [LICENSE](LICENSE)。

AltServer、AltStore 是 AltStore 团队的作品，本工具只是它的图形化外壳，
不修改、不重新分发 AltServer 本体。请自行从 <https://altstore.io> 下载安装。

## 免责声明

仅用于给自己拥有的设备安装自己有权使用的应用。请遵守所在地区法律与 Apple 的相关条款。
