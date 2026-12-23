import AppKit
import Security

func fail(_ message: String) -> Never {
    fputs(message + "\n", stderr)
    exit(1)
}

let path = CommandLine.arguments[2]
let bundle = URL(fileURLWithPath: path)
func running() -> NSRunningApplication? {
    let apps = NSRunningApplication.runningApplications(withBundleIdentifier: "com.clipharbor.app")
    guard apps.count <= 1 else { fail("检测到多个 ClipHarbor 实例，请先正常退出其他副本。") }
    guard let app = apps.first else { return nil }
    guard app.bundleURL?.path == path else { fail("运行中的 ClipHarbor 路径不匹配，已停止。") }
    return app
}

switch CommandLine.arguments[1] {
case "unlock":
    let directory = FileManager.default.homeDirectoryForCurrentUser
    let file = directory.appendingPathComponent("Library/Application Support/ClipHarbor/Signing/unlock")
    var chain: SecKeychain?
    guard SecKeychainOpen(path, &chain) == errSecSuccess, let chain,
          let password = try? String(contentsOf: file, encoding: .utf8).trimmingCharacters(in: .newlines),
          !password.isEmpty,
          SecKeychainUnlock(chain, UInt32(password.utf8.count), password, true) == errSecSuccess
    else { fail("无法解锁 ClipHarbor 专用钥匙串。") }
case "stop":
    guard let app = running() else { exit(0) }
    guard app.terminate() else { fail("无法请求正常退出。") }
    for _ in 0..<150 {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        if running() == nil { exit(0) }
    }
    fail("退出超时，请检查保存提示。未强制结束应用。")
case "check":
    let center = DistributedNotificationCenter.default()
    let request = UUID().uuidString
    let build = Bundle(url: bundle)?.object(forInfoDictionaryKey: "CFBundleVersion") as? String
    _ = center.addObserver(forName: Notification.Name("com.clipharbor.app.status"),
                                      object: request, queue: .main) { note in
        guard let app = running(), let data = note.userInfo,
              data["pid"] as? Int == Int(app.processIdentifier),
              let build, data["build"] as? String == build,
              let ax = data["accessibility"] as? String,
              let shortcut = data["shortcut"] as? String,
              let login = data["login"] as? String else { return }
        print("PID=\(app.processIdentifier) build=\(build) accessibility=\(ax) shortcut=\(shortcut) login=\(login)")
        if ax == "pending" { print("请在系统设置 → 隐私与安全性 → 辅助功能中允许 ClipHarbor，然后复查。") }
        exit(shortcut == "failed" ? 2 : 0)
    }
    for _ in 0..<24 {
        center.postNotificationName(Notification.Name("com.clipharbor.app.check"), object: request,
                                    userInfo: nil, deliverImmediately: true)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.25))
    }
    fail("未收到安装版 ClipHarbor 的状态响应。")
case "running":
    guard let app = running(), app.isFinishedLaunching else { fail("应用未正常启动。") }
    print("PID=\(app.processIdentifier)")
default: fail("未知操作")
}
