import Foundation

struct DeepSeekBalance: Codable {
    let isAvailable: Bool
    let balanceInfos: [BalanceInfo]
    
    enum CodingKeys: String, CodingKey {
        case isAvailable = "is_available"
        case balanceInfos = "balance_infos"
    }
}

struct BalanceInfo: Codable {
    let currency: String
    let totalBalance: String
    let grantedBalance: String
    let toppedUpBalance: String
    
    enum CodingKeys: String, CodingKey {
        case currency
        case totalBalance = "total_balance"
        case grantedBalance = "granted_balance"
        case toppedUpBalance = "topped_up_balance"
    }
}

struct DeepSeekUsage: Equatable {
    var totalBalance: Double
    var grantedBalance: Double
    var toppedUpBalance: Double
    var todayCost: Double
    let currency: String
}

extension Bundle {
    var appVersionString: String {
        infoDictionary?["CFBundleShortVersionString"] as? String ?? "?.?.?"
    }
}

// MARK: - 服务健康度

enum ServiceHealth: Comparable {
    case healthy
    case warning
    case critical
}

@MainActor
class DataStore: ObservableObject {
    @Published var menuBarTitle: String = "⏳ 加载中..."
    @Published var deepSeekBalance: DeepSeekUsage?
    @Published var tavilyUsage: TavilyUsage?
    @Published var miniMaxUsage: MiniMaxUsage?
    @Published var openRouterUsage: OpenRouterUsage?
    @Published var commandCodeUsage: CommandCodeUsage?
    @Published var openDesignUsage: OpenDesignUsage?
    @Published var openDesignStale = false
    private var lastSuccessfulOpenDesign: OpenDesignUsage?
    @Published var openCodeUsage: OpenCodeUsage?
    @Published var openCodeNeedsLogin: Bool = false
    @Published var openCodeStatus: OpenCodeStatus = .notConfigured
    @Published var lastRefreshTime: Date?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var healthLevel: ServiceHealth = .healthy
    @Published var isOpenCodeLoggingIn = false
    @Published var tavilyRateLimited = false
    @Published var tavilyKeyConfigured = false
    private var lastSuccessfulTavily: TavilyUsage?
    @Published var networkSpeed: NetworkSpeedMonitor.Speed?
    @Published var hindsightStats: HindsightStats?
    @Published var hindsightAvailable: Bool = false
    @Published var nextRefreshAt: Date?
    @Published var temperatureData: TemperatureData?
    @Published var fanRpm: Int?
    @Published var fanCpuTemp: Double?
    @Published var fanGpuTemp: Double?
    @Published var fanFailed = false
    @Published var fanAutoRefresh = false
    private var fanAutoTimer: Timer?
    private var fanFetching = false
    
    func refreshAll() async {
        isLoading = true
        errorMessage = nil
        
        // 并行获取所有数据
        async let dsBalance = DeepSeekService.fetchBalance()
        async let dsUsage = fetchDeepSeekUsage()
        async let tvUsage = fetchTavilyUsage()
        async let ocUsage = fetchOpenCodeUsage()
        async let mxUsage = MiniMaxService.fetchTokenPlan()
        async let orUsage = OpenRouterService.fetchUsage()
        async let ccUsage = CommandCodeService.fetchUsage()
        async let odUsage = OpenDesignService.fetchUsage()
        
        let ds = await dsBalance
        print("📊 refreshAll: DeepSeek balance = \(ds?.totalBalance != nil ? String(ds!.totalBalance) : "nil")")
        let dsUsageData = await dsUsage
        let hasTavilyKey = !(KeychainHelper.get(key: "tavily_api_key") ?? "").isEmpty
        self.tavilyKeyConfigured = hasTavilyKey
        let tavilyData = await tvUsage
        print("📊 refreshAll: Tavily data = \(tavilyData != nil ? "\(tavilyData!.plan) used:\(tavilyData!.creditsUsed)/\(tavilyData!.monthlyLimit)" : "nil")")
        let openCodeData = await ocUsage
        let miniMaxData = await mxUsage
        let openRouterData = await orUsage
        let commandCodeData = await ccUsage
        let openDesignData = await odUsage
        
        // 合并 DeepSeek 余额和今日消耗
        if var balance = ds {
            balance.todayCost = dsUsageData?.todayCost ?? 0
            self.deepSeekBalance = balance
        } else if let usageData = dsUsageData {
            self.deepSeekBalance = usageData
        } else {
            self.deepSeekBalance = nil
        }
        
        if let tvData = tavilyData {
            if tvData.isRateLimited {
                // 限流时保留上次成功数据（如有），标记限流状态
                self.tavilyRateLimited = true
                if let cached = lastSuccessfulTavily {
                    self.tavilyUsage = cached
                } else {
                    self.tavilyUsage = nil
                }
            } else {
                self.tavilyUsage = tvData
                self.lastSuccessfulTavily = tvData
                self.tavilyRateLimited = false
            }
        } else if lastSuccessfulTavily != nil {
            self.tavilyRateLimited = true
        } else {
            self.tavilyUsage = nil
            self.tavilyRateLimited = false
        }
        
        // OpenCode
        if let oc = openCodeData {
            self.openCodeUsage = oc
            self.openCodeNeedsLogin = oc.needsLogin
            self.openCodeStatus = oc.status
        } else {
            let url = UserDefaults.standard.string(forKey: "openCodeWorkspaceURL") ?? ""
            let hasGoKey = !(KeychainHelper.get(key: "opencode_go_api_key") ?? "").isEmpty
            if url.isEmpty && !hasGoKey {
                self.openCodeStatus = .notConfigured
                self.openCodeNeedsLogin = false
            } else {
                // 有 URL 但获取失败 → 可能是 cookie 过期
                self.openCodeStatus = .fetchFailed
                self.openCodeNeedsLogin = true
                self.openCodeUsage = OpenCodeUsage(status: .fetchFailed)
            }
        }

        // MiniMax Token Plan
        self.miniMaxUsage = miniMaxData

        // OpenRouter 账户用量
        self.openRouterUsage = openRouterData

        // Command Code 用量
        self.commandCodeUsage = commandCodeData

        // Open Design AMR（vela billing preflight）— 单次失败保留上次成功数据，不显示「暂无数据」
        if let od = openDesignData {
            self.openDesignUsage = od
            self.lastSuccessfulOpenDesign = od
            self.openDesignStale = false
        } else if let cached = lastSuccessfulOpenDesign {
            self.openDesignUsage = cached
            self.openDesignStale = true
        } else {
            self.openDesignUsage = nil
            self.openDesignStale = false
        }
        
        self.lastRefreshTime = Date()
        let interval = UserDefaults.standard.object(forKey: "refreshInterval") as? Double ?? 300
        self.nextRefreshAt = Date().addingTimeInterval(interval)
        self.isLoading = false
        
        self.updateHealthLevel()
        self.updateMenuBarTitle()
    }
    

    // MARK: - 数据获取（原 PythonBridge）

    private func fetchDeepSeekUsage() async -> DeepSeekUsage? {
        if let todayCost = await DeepSeekUsageScraper.fetchTodayUsage() {
            return DeepSeekUsage(
                totalBalance: 0,
                grantedBalance: 0,
                toppedUpBalance: 0,
                todayCost: todayCost,
                currency: "CNY"
            )
        }
        return nil
    }

    private func fetchTavilyUsage() async -> TavilyUsage? {
        return await TavilyService.fetchUsage()
    }

    private func fetchOpenCodeUsage() async -> OpenCodeUsage? {
        return await withTaskGroup(of: OpenCodeUsage?.self) { group in
            group.addTask {
                let url = UserDefaults.standard.string(forKey: "openCodeWorkspaceURL") ?? ""
                if url.isEmpty {
                    // 无工作区 URL 时仅 Go API key 可查（无 key 返回 nil）
                    return await OpenCodeService.shared.fetchUsageViaAPIKey()
                }
                return await OpenCodeService.shared.fetchUsage(urlString: url)
            }
            // 15 秒超时兜底，避免 WKWebView 卡死整个刷新
            group.addTask {
                try? await Task.sleep(nanoseconds: 15_000_000_000)
                return nil
            }
            
            if let result = await group.next() {
                group.cancelAll()
                return result
            }
            return nil
        }
    }
    
    private func updateHealthLevel() {
        // Critical 优先检查
        if let ds = deepSeekBalance, ds.totalBalance < 5 {
            healthLevel = .critical
            return
        }
        if openCodeStatus == .fetchFailed {
            healthLevel = .critical
            return
        }
        
        // Warning 检查
        if let ds = deepSeekBalance, ds.totalBalance < 20 {
            healthLevel = .warning
            return
        }
        if let tv = tavilyUsage, tv.monthlyLimit > 0,
           Double(tv.remaining) / Double(tv.monthlyLimit) < 0.25 {
            healthLevel = .warning
            return
        }
        if let mx = miniMaxUsage, mx.hasSubscriptionData {
            // 任一模型 5h 或周窗口剩余 < 25% 都算告警
            let minInterval = mx.models.compactMap { $0.intervalRemainingPercent }.min() ?? 100
            let minWeekly = mx.models.compactMap { $0.weeklyRemainingPercent }.min() ?? 100
            if minInterval < 25 || minWeekly < 25 {
                healthLevel = .warning
                return
            }
        }
        if let or = openRouterUsage, or.hasUsageData, or.usedPercent >= 75 {
            // OpenRouter 额度使用 >= 75% 告警
            healthLevel = .warning
            return
        }
        if let cc = commandCodeUsage, cc.monthlyUsedPercent >= 90 {
            // Command Code 月度额度使用 >= 90% 告警
            healthLevel = .warning
            return
        }
        if let od = openDesignUsage, od.maxUsedPercent >= 80 {
            // Open Design 任一窗口使用 >= 80% 告警
            healthLevel = .warning
            return
        }
        if let oc = openCodeUsage, let pct = oc.rpcUsagePercent, pct > 80 {
            healthLevel = .warning
            return
        }
        if openCodeStatus == .noCookies || openCodeStatus == .needsLogin {
            healthLevel = .warning
            return
        }
        
        // 默认健康
        healthLevel = .healthy
    }
    
    private func updateMenuBarTitle() {
        // 菜单栏标题已由 updateNetworkSpeed() 专用于显示网速
        // 不再覆盖 AI 数据到标题
    }
    
    // MARK: - 网速更新
    
    func updateNetworkSpeed() {
        let speed = NetworkSpeedMonitor.shared.getSpeed()
        networkSpeed = speed

        var parts: [String] = []
        if let td = temperatureData {
            if let temp = td.cpuTemperature ?? td.batteryTemperature {
                parts.append("\(String(format: "%.1f", temp))°C")
            }

        }
        if let s = speed {
            parts.append("↓\(shorten(s.download)) ↑\(shorten(s.upload))")
        } else {
            parts.append("⏳ 网速...")
        }
        menuBarTitle = parts.joined(separator: " ")
    }
    
    /// 缩短速度显示：≥1 MB/s 显示 M，<1 MB/s 显示 K
    private func shorten(_ speed: String) -> String {
        speed.replacingOccurrences(of: " MB/s", with: "M")
             .replacingOccurrences(of: " KB/s", with: "K")
             .replacingOccurrences(of: " ", with: "")
    }
    
    // MARK: - Hindsight 刷新
    
    func refreshHindsight() async {
        let stats = await HindsightService.shared.fetchStats()
        if stats != nil {
            hindsightStats = stats
            hindsightAvailable = true
        } else {
            hindsightAvailable = await HindsightService.shared.checkHealth()
        }
    }
    
    // MARK: - 温度刷新
    
    func refreshTemperature() {
        temperatureData = TemperatureMonitor.shared.getStatus()
    }

    /// 手动刷新远程风扇状态（ssh 阻塞调用放后台；SSH 地址/服务名未配置时直接标记失败）
    func refreshFan() {
        let target = UserDefaults.standard.string(forKey: "fanSshTarget") ?? ""
        let unit = UserDefaults.standard.string(forKey: "fanSystemdUnit") ?? ""
        guard !target.isEmpty, !unit.isEmpty else {
            fanRpm = nil
            fanCpuTemp = nil
            fanGpuTemp = nil
            fanFailed = true
            return
        }
        // 上一次 ssh 还没回来就跳过本次（自动模式下防止进程堆积）
        guard !fanFetching else { return }
        fanFetching = true
        Task.detached { [weak self] in
            let status = RemoteFanMonitor.fetchStatus(target: target, unit: unit)
            await MainActor.run {
                guard let self else { return }
                self.fanRpm = status.rpm
                self.fanCpuTemp = status.cpuTemp
                self.fanGpuTemp = status.gpuTemp
                self.fanFailed = (status.rpm == nil)
                self.fanFetching = false
            }
        }
    }

    /// 风扇自动刷新开关：勾选后按「网速刷新」设置的周期自动刷新，状态持久化
    func setFanAutoRefresh(_ on: Bool) {
        let changed = (fanAutoRefresh != on)
        fanAutoRefresh = on
        // 只在值真变化时写 UserDefaults：写默认值会触发 didChangeNotification
        // → userDefaultsDidChange → fanAutoIntervalDidChange → 这里，不限就死循环
        if changed {
            UserDefaults.standard.set(on, forKey: "fanAutoRefresh")
        }
        fanAutoTimer?.invalidate()
        fanAutoTimer = nil
        guard on else { return }
        let interval = min(max(UserDefaults.standard.object(forKey: "networkSpeedInterval") as? Double ?? 1, 1), 10)
        let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshFan() }
        }
        RunLoop.main.add(timer, forMode: .common)
        fanAutoTimer = timer
    }

    /// 「网速刷新」间隔设置变化时，按新周期重建风扇自动刷新定时器
    func fanAutoIntervalDidChange() {
        guard fanAutoRefresh else { return }
        setFanAutoRefresh(true)
    }
}
