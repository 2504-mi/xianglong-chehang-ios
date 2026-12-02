# 祥隆车行 · iOS 壳

一个全屏 WKWebView 外壳，加载门店系统 `https://chehang.xlch.click`。

**这不是一套原生业务代码** —— 业务全在网页里，这个 App 只负责：
把网址包进一个没有地址栏、没有浏览器菜单的全屏窗口，加上 App 图标、相机权限、返回手势。

这样做的好处：网页改完刷新即生效，不用重新发版；App 只在极少数系统级能力变化时才需要重打包。

## 目录

```
Sources/
  AppDelegate.swift              启动入口
  WebShellViewController.swift   WKWebView 外壳（链接拦截 / 权限弹窗 / 网络失败重试）
  Info.plist                     中文名、相机/相册/麦克风权限声明
  Assets.xcassets/AppIcon        1024 图标
project.yml                      xcodegen 的工程描述（不提交 .xcodeproj，CI 里现生成）
.github/workflows/build.yml      macOS runner 上编译出未签名 ipa
```

## 怎么出 ipa

推到 GitHub 后，Actions 里的 `build-ipa` 会自动跑，产物在
`Actions → 最近一次运行 → Artifacts → XianglongChehang-ipa`（保留 90 天）。

也可以手动触发：仓库页 **Actions → build-ipa → Run workflow**。

产物是**未签名**的 `.ipa`，需要用你自己的证书签名后再装：

- **Sideloadly**（Windows/Mac 都行）：拖入 ipa，登录 Apple ID，它会用免费开发者证书签
- **AltStore / SideStore**：同上，装上后 7 天续签一次
- **企业证书 / 已购买签名服务**：直接用他们的工具签
- **自己开发机**：Xcode → Window → Devices，或 `codesign` + `ideviceinstaller`

免费的 Apple ID 签名有效期 7 天，企业证书看证书本身。

## 改网址

`Sources/WebShellViewController.swift` 里的 `homeURLString`。
