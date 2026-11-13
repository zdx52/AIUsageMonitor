---
title: 菜单栏网速偶发掉 0 —— getifaddrs 的 32 位计数器每 4 GiB 回绕
date: 2026-11-13
category: workflow
module: 网速采样（NetworkSpeedMonitor / AppDelegate timer）
problem_type: logic_error
severity: medium
symptoms:
  - 浏览器明明在下载，菜单栏却显示 ↓0K ↑0K
  - 只在偶发时段出现，同一个下载任务前几秒正常
root_cause: logic_error
resolution_type: code_fix
tags: [network-speed, getifaddrs, if-data, 32bit-counter, wrap-around, menu-bar, timer]
---

# 菜单栏网速偶发掉 0 —— getifaddrs 的 32 位计数器每 4 GiB 回绕

## Problem

菜单栏的 ↓↑ 网速偶尔在下载进行中掉到 0，几秒后自己恢复。用户看到的现象是「浏览器有速度，这里没有显示」。

## Symptoms

- 下载中菜单栏显示 `↓0K ↑0K`，浏览器下载器同时显示正常速度
- 偶发，不是每个下载都出现
- 温度等其他字段看起来正常

## What Didn't Work

- **怀疑多接口重复累加**（macOS 每个接口有 AF_LINK/AF_INET/AF_INET6 多个条目）：实测写 C 探针遍历，只有 `AF_LINK` 条目带 `ifa_data`，其余为 `NULL`，累加不重复。排除。
- **怀疑主线程被卡住**（Timer 不触发）：`sample AIUsageMonitor 3` 抓栈，主线程 100% 在 `NSApplication run` 等事件，正常。排除。
- **怀疑 Timer 在 default RunLoop mode 被菜单交互阻塞**：确实是真实缺陷（见 Solution 第 3 点），但只解释"点菜单时冻住"，解释不了下载中掉 0。

## Solution

三件事一起修：

1. **逐网卡差分 + 32 位回绕补偿**（根因）

```swift
/// 32 位计数器差值，新值小于旧值即回绕一次（每 4 GiB 一轮）
private static func delta(_ prev: UInt32, _ cur: UInt32) -> UInt64 {
    let d: UInt64 = cur >= prev
        ? UInt64(cur - prev)
        : UInt64(UInt32.max - prev) + 1 + UInt64(cur)
    return d > maxDelta ? 0 : d     // maxDelta = 1 GiB：超过视为接口重置
}
```

每个网卡各自保存上一次的 `(rx, tx)`，只对**上一次也存在**的接口做差分（新出现的接口第一帧不计）。

2. **时间基准换单调时钟**：`DispatchTime.now().uptimeNanoseconds` 替代 `Date()`，避免系统改时间/校时造成的 elapsed 异常。

3. **Timer 加 `.common` mode + 间隔可配置**：`Timer.scheduledTimer` 默认只进 default mode，点开菜单/popover（eventTracking）期间不触发。补一句
   `RunLoop.main.add(timer, forMode: .common)`；间隔从 UserDefaults `networkSpeedInterval`（设置页 1/2/3/5 秒）读取，`userDefaultsDidChange` 里重建 timer 做到保存即生效。

## Why This Works

`getifaddrs` 返回的 `ifa_data` 指向 `struct if_data`，其中 `ifi_ibytes` / `ifi_obytes` 是 **`u_int32_t`**（见 SDK `net/if_var.h`）。内核真实计数是 64 位（`netstat -ib` 读的是 `if_data64`），但 getifaddrs 这条路径只给你低 32 位，**每 4 GiB 归零一次**。

旧代码把多个接口的 32 位值**先求和再差分**，一旦某个接口跨过回绕点，总和下降 → `current >= prev` 为假 → delta 被钳成 0 → 显示 0。

本机实测对照（同一时刻）：

| 来源 | en0 累计收字节 |
| --- | --- |
| `netstat -ib`（64 位） | 6,372,374,440 |
| `getifaddrs`（32 位，探针） | 2,077,410,304 |

差值恰为一个 4 GiB 加采样间隔内的增量 —— 计数器早绕过了。

逐网卡补偿有效的依据：采样间隔 1 秒，单个网卡 1 秒内的真实增量远小于 4 GiB，所以「新值 < 旧值」必然是回绕而不是别的，补一个 `2^32` 就是真值。

## Prevention

- 读 macOS 网络/磁盘等内核计数器，先确认字段位宽：`if_data` 是 32 位，需要 64 位只能走 `sysctl NET_RT_IFLIST2` 解 `if_data64`。本机 Wi-Fi 一天几个 GiB，4 GiB 一绕，必然踩到。
- 差分类代码不要"检测到下降就返回 0"，那是掩盖症状；要判断是回绕（补 2^32）还是接口重置（置 0）。用「单次增量上限」（这里 1 GiB）区分两者。
- 自检方式：把 `NetworkSpeedMonitor.swift` 和一个小 `main.swift` 一起 `swiftc` 编成命令行探针，跑 6 秒打印读数，空闲时应当稳定 0 且无假峰值。
- 菜单栏类 app 的周期性 Timer 一律加 `.common`，否则菜单/弹窗一开就停更。

## 附带：每秒重绘的真实成本

面板从 3 秒改 1 秒后实测（本机，20 秒窗口）：

| 采样间隔 | CPU 增量 | 折算 |
| --- | --- | --- |
| 1 秒 | 0.28 s | ~1.4% |
| 5 秒 | 0.11 s | ~0.55% |

单次 `getifaddrs` 采样只花 31 µs（3000 次计时平均），全天 86400 次约 2.7 秒 CPU —— 成本几乎全在**每秒一次的状态栏文字重绘**，不在采样。所以做了两件优化：菜单栏标题内容指纹相同就跳过重绘；间隔开放给用户配置。
