# AIUsageMonitor Solutions

项目经验沉淀库（Compound Engineering 模式）。

每次修完 bug / 踩完坑 / 定下约定，把"症状 → 根因 → 修复 → 预防"写成一篇文章放在这里。
下一个 agent（或未来的自己）开工前先读这里，避免重复踩坑。

## 索引

| 文档 | 类型 | 主题 |
| --- | --- | --- |
| [git-push-release-workflow.md](workflow/git-push-release-workflow.md) | 工作流 | Git 推送三件套 + Release 三件套 |
| [web-new-style-novel-structure.md](workflow/web-new-style-novel-structure.md) | 架构模式 | Web 前端兼容新开书结构（设定/大纲/追踪 目录 fallback） |
| [app-bundle-deploy.md](deployment/app-bundle-deploy.md) | 工具决策 | deploy.sh 一键部署 + 版本号同步 |
| [keychain-acl-resign.md](deployment/keychain-acl-resign.md) | Bug 排查 | ad-hoc 重签名使 keychain ACL 失联 → SecItemCopyMatching 阻塞 securityd，填 key 无效 |
| [openrouter-usage-integration.md](deployment/openrouter-usage-integration.md) | 架构模式 | OpenRouter 用量监控：/credits 余额 + Analytics API 当日花费（Management Key / UTC 日对齐 / 字段防御解析） |
| [vol3-h1-parent-outline-parsing.md](workflow/vol3-h1-parent-outline-parsing.md) | Bug 排查 | 卷3 H1 父卷标注 + 全 H1 单元细纲文件不被 parse_outline 识别 → 父卷空壳 / 章节未分类 / 总览缺卡 |
| [network-speed-32bit-counter-wrap.md](workflow/network-speed-32bit-counter-wrap.md) | Bug 排查 | 菜单栏网速偶发掉 0 = getifaddrs 的 `if_data.ifi_ibytes` 是 32 位、每 4 GiB 回绕 → 逐网卡差分补 2^32；顺带 Timer `.common` 与每秒重绘成本 |
| [settings-panel-two-column.md](deployment/settings-panel-two-column.md) | 架构模式 | 设置页改左右两列；宽度在 SettingsPanel 硬编码两处（contentRect + setContentSize），必须与 `.frame(width:)` 同步改；回归测试勿写死数据规模 |
| [commandcode-usage-integration.md](deployment/commandcode-usage-integration.md) | 架构模式 | Command Code GOAT 用量监控：CLI /usage 同源的 /alpha/* 端点（whoami / billing/credits / subscriptions / usage/summary） |
| [opencode-go-api-key-usage.md](deployment/opencode-go-api-key-usage.md) | 架构模式 | OpenCode GO 用量直查：Go API key 调 /zen/go/v1/usage（rolling/weekly/monthly），无 key 回退 cookie/RPC |
| [aiusagemonitor-ui-usage-display-20260916.md](workflow/aiusagemonitor-ui-usage-display-20260916.md) | Bug 排查 | Command Code 月度额度布局遮挡 + Tavily 免费版 `plan_limit: null` 解码错误 + key 配置状态区分 |
| [flask-web-in-swift-app.md](deployment/flask-web-in-swift-app.md) | 架构决策 | Flask web 集成进 Swift 菜单栏 app（路径依赖/venv/进程管理） |
| [dock-window-presence.md](deployment/dock-window-presence.md) | 架构模式 | 菜单栏 app 窗口开→Dock 图标出现、全关→消失（activationPolicy 动态切换） |
| [blank-swiftui-settings-window-on-launch.md](deployment/blank-swiftui-settings-window-on-launch.md) | Bug 排查 | 启动弹出空白「AIUsageMonitor 设置」窗口 = 唯一的 SwiftUI `Settings` 场景被 macOS 自动呈现 → 改纯 AppKit 入口 |
| [github-auth-token.md](tooling/github-auth-token.md) | 工具决策 | GITHUB_TOKEN / gh CLI 认证方式 |
| [popover-button-focus-ring.md](workflow/popover-button-focus-ring.md) | Bug 排查 | 弹窗内按钮"一直有框" = 焦点环非样式，`.focusable(false)` 解决；换 buttonStyle 无用 |
| [repo-format-conventions.md](conventions/repo-format-conventions.md) | 约定 | README/About/版本号格式规范 |
| [remote-gpu-temp-edge-only.md](workflow/remote-gpu-temp-edge-only.md) | Bug 排查 | 远程风扇卡片「GPU 温度」实为 amdgpu edge 板温（zzz 无 junction 传感器）→ 改标「GPU 板温（参考）」弱化展示，CPU Tctl 为主参考 |
