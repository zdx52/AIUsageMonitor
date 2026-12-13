import Foundation

/// 远程风扇状态：转速 + CPU/GPU 温度，一次 SSH 全部取回。
/// 目标地址与服务名全部来自用户设置，代码不硬编码任何基础设施信息。
struct FanStatus {
    let rpm: Int?
    let cpuTemp: Double?
    let gpuTemp: Double?
}

enum RemoteFanMonitor {
    /// 同步 ssh 调用（Process 阻塞线程），只允许从后台 Task 调用。
    /// 一条命令取三样：守护进程日志行（actual= 转速 + CPU= 温度）、amdgpu hwmon 温度（GPU）。
    static func fetchStatus(target: String, unit: String) -> FanStatus {
        let remoteCmd = """
        journalctl -u \(unit) -n 1 -o cat; echo ===GPU===; \
        for h in /sys/class/hwmon/hwmon*; do \
          if [ -f "$h/name" ] && [ "$(cat $h/name)" = "amdgpu" ]; then cat $h/temp1_input 2>/dev/null; fi; \
        done
        """
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
        task.arguments = [
            "-o", "BatchMode=yes",
            "-o", "ConnectTimeout=8",
            target,
            remoteCmd,
        ]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        do {
            try task.run()
        } catch {
            return FanStatus(rpm: nil, cpuTemp: nil, gpuTemp: nil)
        }
        task.waitUntilExit()
        guard task.terminationStatus == 0 else {
            return FanStatus(rpm: nil, cpuTemp: nil, gpuTemp: nil)
        }
        let output = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let parts = output.components(separatedBy: "===GPU===")
        let fanPart = parts.first ?? ""
        let gpuPart = parts.count > 1 ? parts[1] : ""
        return FanStatus(
            rpm: parseRpm(fanPart),
            cpuTemp: parseCpuTemp(fanPart),
            gpuTemp: parseGpuTemp(gpuPart)
        )
    }

    /// 日志行格式：[23:49:22] CPU=67.4C want=3397 field=3255 actual=3810
    static func parseRpm(_ output: String) -> Int? {
        guard let range = output.range(of: "actual=") else { return nil }
        let digits = output[range.upperBound...].prefix(while: \.isNumber)
        return Int(digits)
    }

    /// 从同一日志行解析 CPU=67.4C 里的温度
    static func parseCpuTemp(_ output: String) -> Double? {
        guard let range = output.range(of: "CPU=") else { return nil }
        let num = output[range.upperBound...].prefix(while: { $0.isNumber || $0 == "." })
        return Double(num)
    }

    /// GPU 温度段：amdgpu hwmon temp1_input 输出（毫摄氏度，如 45500 → 45.5°C）。
    /// 注意：zzz(Strix Halo) 驱动只暴露 edge 板温、无 junction 核心结温，此值仅作参考。
    static func parseGpuTemp(_ segment: String) -> Double? {
        for line in segment.split(separator: "\n") {
            let token = line.trimmingCharacters(in: .whitespaces)
            if let milli = Double(token), milli > 0 {
                return milli / 1000
            }
        }
        return nil
    }
}