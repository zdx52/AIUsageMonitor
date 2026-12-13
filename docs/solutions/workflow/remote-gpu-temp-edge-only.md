---
title: 远程风扇卡片「GPU 温度」实为 edge 板温——改标「GPU 板温（参考）」并弱化，CPU Tctl 为主参考
date: 2026-12-13
category: workflow
module: 风扇卡片 / RemoteFanMonitor
problem_type: ui_bug
severity: low
symptoms:
  - 用户摸机器感觉烫手，但 app「GPU 温度」只显示 50 多度，怀疑读数不对
root_cause: zzz(Strix Halo) amdgpu 驱动只暴露 edge 板温传感器，无 junction 核心结温，标签未标明测点位置导致误读
resolution_type: 展示口径校准（非读数 bug）
tags: [temperature, amdgpu, edge, junction, hwmon, zzz, rocm-smi]
---

# 远程风扇卡片「GPU 温度」实为 edge 板温

## Problem

用户质疑 zzz 温度读数不对（机器感觉烫但显示偏低）。排查结论：**读数链路本身没坏，是展示口径误导**——app 把 amdgpu 的 edge（板边）温度当「GPU 温度」展示，用户以为那是核心温度。

## Symptoms

- 机器高负载发热明显，app 风扇卡片「GPU 温度」只有 50~59°C
- CPU 温度（守护进程日志 `CPU=` 值）与传感器实时值一致，排除链路问题

## What Didn't Work

- 无失败尝试——这不是 bug，读数是真实的，只是测点位置（edge ≠ junction）没向用户标明

## Solution

实测证据（2026-12-13，zzz / Strix Halo AI Max 395）：

```bash
# amdgpu hwmon 只有一个温度传感器，label=edge
ls /sys/class/hwmon/hwmon12/          # 只有 temp1_input，无 temp2
cat /sys/class/hwmon/hwmon12/temp1_label   # → edge
rocm-smi --showtemp                   # → "Temperature (Sensor edge) (C)"，同样只有 edge
# CPU 侧交叉验证一致：
journalctl -u brb02-temp-sync -n 1 -o cat  # → CPU=70.9C
cat /sys/class/hwmon/hwmon8/temp1_input    # → 70875（Tctl，同一时刻）
```

改动（`MenuBarView.swift`）：

- 「GPU 温度」→「GPU 板温（参考）」，`UsageRow` 新增 `muted: Bool = false` 参数弱化该行（字号 caption、字重 regular、颜色 secondary）
- 「CPU 温度」保持主参考（Strix Halo 是 CPU+GPU 单芯片，k10temp Tctl 更能代表整颗芯片热度）
- `RemoteFanMonitor.parseGpuTemp` 注释标明 edge 口径

## Why This Works

edge 是板边温度，高负载下通常比核心结温低 10~20°C；这台机器的驱动根本不暴露 junction，没有更核心的传感器可换。标明口径 + 弱化展示 + CPU 为主参考，消除「读数不对」的误判。

## Prevention

- 远程读温度先 `cat temp*_label` 确认测点（edge/surface/junction 差异巨大），再决定展示口径
- hwmon 编号随重启漂移（本机 k10temp=hwmon8、amdgpu=hwmon12 只是当前值），一律按 name 匹配——`brb02-temp-sync.py` 的 glob+name 做法是正确范式
- 传感器口径不明时，展示上标「参考」并弱化，不要与主指标平级