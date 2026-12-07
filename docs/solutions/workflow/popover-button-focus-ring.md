---
title: 菜单栏弹窗内按钮自带"框" = 焦点环，.focusable(false) 解决
date: 2026-12-08
category: workflow
module: MenuBarView
problem_type: bug_issue
severity: low
applies_when:
  - 菜单栏弹窗（NSPopover/SwiftUI）里新增按钮后用户反馈"有个框不美观"
tags: [swiftui, popover, focus-ring, button-style]
---

# 弹窗内按钮的"框"是焦点环，换 buttonStyle 没用

## 症状

菜单弹窗卡片里加了一个刷新按钮，用户反馈"一直有一个框"。先后试过
`.borderless`、`.plain`、默认样式（与底部按钮行完全相同的写法），框依然存在。

## 根因

不是按钮样式（bezel）问题，是**键盘焦点环**：弹窗打开时 macOS 把焦点给
视图树里第一个可聚焦控件。底部按钮行在树末尾抢不到焦点，而卡片里的按钮
位置靠前就中招——默认样式还会叠加高亮底色，看起来像"带框"。

## 修复

给按钮加 `.focusable(false)`，退出焦点序列：

```swift
Button(action: { ... }) {
    Label("刷新", systemImage: "arrow.clockwise")
}
.focusable(false)
```

## 预防

- 弹窗里"样式怎么换都有框" → 先怀疑焦点环，别再折腾 buttonStyle
- 验证手段：`osascript` 点击状态栏项打开弹窗 + `screencapture` 截图，
  自己看焦点落在哪个控件上（cua-driver 不可用时的替代方案）
- 焦点会让给下一个可聚焦控件（本次是底部「刷新」），属系统行为，一般无需处理

## Related

- settings-panel-two-column.md — 同一弹窗面板的布局约定