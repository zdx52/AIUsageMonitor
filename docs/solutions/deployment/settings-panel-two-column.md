---
title: 设置面板改左右两列 —— 宽度在 SettingsPanel 里硬编码，必须同时改
date: 2026-11-13
category: deployment
module: 设置窗口（SettingsView / SettingsPanel）
problem_type: architecture_pattern
severity: medium
applies_when:
  - 设置页内容变长，要改布局（分栏 / 分组 / 加宽）
  - 新建 NSPanel / 窗口承载 SwiftUI 视图
tags: [swiftui, nspanel, settings, layout, two-column, hardcoded-width]
---

# 设置面板改左右两列 —— 宽度在 SettingsPanel 里硬编码，必须同时改

## Context

AIUsageMonitor 的设置页是 9 个 GroupBox 顺序堆在一列里：显示设置、DeepSeek、Tavily、OpenRouter、Command Code、Open Design、MiniMax、OpenCode GO、刷新间隔。总高约 1400pt，全靠在 480pt 宽的窗口里滚，用户要求改成左右两列。

## Guidance

**SwiftUI 侧（SettingsView.swift）**：顶部标题栏（标题 / 版本号 / 保存 / 关闭）移出 ScrollView，固定在面板顶部；主体用 `HStack(alignment: .top)` 分两列，每列一个 `VStack(spacing: 16)` 并 `.frame(maxWidth: .infinity, alignment: .leading)` 让两列等宽。

```swift
VStack(alignment: .leading, spacing: 12) {
    HStack { /* 标题 / 保存 / 关闭 */ }
    Divider()
    ScrollView {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 16) { /* 左列 5 张卡 */ }
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 16) { /* 右列 4 张卡 */ }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
    }
}
.padding()
.frame(width: 960)      // 只定宽，高度交给面板 fittingSize 自适应
```

分栏原则：按内容高度配平（左 5 张较矮的卡 ≈ 680pt，右 4 张较高的卡 ≈ 660pt），别把两张大卡堆同一列。

**AppKit 侧（SettingsPanel.swift）：宽度是硬编码的两处，必须一起改**：

```swift
NSPanel(contentRect: NSRect(x: 0, y: 0, width: 960, height: 10), ...)   // ① 初值
panel.setContentSize(NSSize(width: 960, height: height))                // ② 实际生效
```

高度保持原有逻辑（`fittingSize` 取内容高，clamp 400–800）不动，只改宽度。

## Why This Matters

`SettingsView` 的 `.frame(width:)` 和 `SettingsPanel` 的 `setContentSize` 是**两个独立的宽度声明**。只改 SwiftUI 那个，`setContentSize(480, …)` 会把内容裁掉一半 —— 两列布局看起来像"右列不见了"，很容易误判成 SwiftUI 布局写错。

反过来，只改面板不改 `.frame(width:)` 时，视图宽 480 但窗口 960，内容靠左缩成一坨。

## When to Apply

- 改任何用 `NSHostingView` 装 SwiftUI 的自定义窗口尺寸时
- 内容分栏/加卡片导致宽度需求变化时

## Examples

改前（单列）：

```
窗口 480 × 自适应高（内容 ~1400pt，全程滚动）
```

改后（两列）：

```
窗口 960 × 自适应高（单列 ~700pt，滚动量减半）
左列：👁️ 显示设置 · 🐋 DeepSeek · 🔍 Tavily · 🌐 OpenRouter · ⏱️ 刷新间隔
右列：🐐 Command Code · 🧩 Open Design · ✨ MiniMax · 🔄 OpenCode GO
```

## 同类坑：回归测试别写死数据规模

`web/test_vol3_parse.py` 最初断言 `len(vols) == 3` 且章节 `1-120`。小说写到卷4（1-160 章）后测试直接失败，看着像解析回归、实际是数据长了。改成按**卷名定位** + 断言"章节号从 1 起连续、无重复"后，数据继续增长也不会误报；要防的真回归（重复章、跳号、父卷套重名子卷）仍然拦得住。
