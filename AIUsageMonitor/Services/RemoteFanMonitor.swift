import Foundation

/// 远程风扇转速：SSH（免密登录）读指定 systemd 服务日志里最新的 actual= 值。
/// 目标地址与服务名全部来自用户设置，代码不硬编码任何基础设施信息。
enum RemoteFanMonitor {
    /// 同步 ssh 调用（Process 阻塞线程），只允许从后台 Task 调用
    static func fetchRpm(target: String, unit: String) -> Int? {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
        task.arguments = [
            "-o", "BatchMode=yes",
            "-o", "ConnectTimeout=8",
            target,
            "journalctl -u \(unit) -n 1 -o cat",
        ]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        do {
            try task.run()
        } catch {
            return nil
        }
        task.waitUntilExit()
        guard task.terminationStatus == 0 else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return parseRpm(String(data: data, encoding: .utf8) ?? "")
    }

    /// 日志行格式：[23:49:22] CPU=67.4C want=3397 field=3255 actual=3810
    static func parseRpm(_ output: String) -> Int? {
        guard let range = output.range(of: "actual=") else { return nil }
        let digits = output[range.upperBound...].prefix(while: \.isNumber)
        return Int(digits)
    }
}