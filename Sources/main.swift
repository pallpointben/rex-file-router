import AppKit

let supportDir = FileManager.default.homeDirectoryForCurrentUser
  .appendingPathComponent("Library/Application Support/RexFileRouter")
let logURL = supportDir.appendingPathComponent("router.log")

func log(_ s: String) {
  let line = "\(Date()) \(s)\n"
  if let h = try? FileHandle(forWritingTo: logURL) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); h.closeFile() }
  else { try? line.write(to: logURL, atomically: true, encoding: .utf8) }
}

func run(_ args: [String]) -> Data? {
  let p = Process()
  p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
  p.arguments = args
  var env = ProcessInfo.processInfo.environment
  env["PATH"] = "\(NSHomeDirectory())/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS:/opt/homebrew/bin:/usr/local/bin:\(NSHomeDirectory())/.local/bin:/usr/bin:/bin"
  p.environment = env
  let out = Pipe(); p.standardOutput = out
  let err = Pipe(); p.standardError = err
  do { try p.run() } catch { log("run failed: \(args) \(error)"); return nil }
  let data = out.fileHandleForReading.readDataToEndOfFile()
  let errData = err.fileHandleForReading.readDataToEndOfFile()
  p.waitUntilExit()
  if p.terminationStatus != 0 {
    log("exit \(p.terminationStatus): \(args) \(String(data: errData, encoding: .utf8) ?? "")")
    return nil
  }
  return data
}

func rexSessionID() -> String? {
  guard let d = run(["rex", "client", "ls", "--json"]),
        let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
        let clients = j["clients"] as? [[String: Any]] else { return nil }
  for c in clients {
    if (c["info"] as? [String: Any])?["kind"] as? String == "app",
       let s = (c["session_ids"] as? [String])?.first { return s }
  }
  return nil
}

/// rexopen:///abs/path[:line[:col]] -> (path, line)
func parse(_ url: URL) -> (String, String)? {
  guard var path = url.path.removingPercentEncoding, path.hasPrefix("/") else { return nil }
  var line = ""
  let parts = path.split(separator: ":", omittingEmptySubsequences: false)
  if parts.count >= 2, let n = Int(parts[1]), n > 0 {
    path = String(parts[0]); line = String(n)
  }
  return (path, line)
}

func openFloatingOrigins(session sid: String) -> [(Double, Double)] {
  guard let d = run(["rex", "api", "call", "-s", sid, "session.view"]),
        let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
        let active = j["active_window_id"] as? String,
        let windows = j["windows"] as? [[String: Any]],
        let win = windows.first(where: { $0["window_id"] as? String == active }),
        let layers = win["layers"] as? [[String: Any]] else { return [] }
  return layers.compactMap { l in
    guard l["kind"] as? String == "floating", let b = l["bounds"] as? [Double], b.count == 4 else { return nil }
    return (b[0], b[1])
  }
}

/// Places each new pane one step down and left of the base, using the first free slot.
func staggeredBounds(session sid: String) -> [Double] {
  let (baseX, baseY, w, h, step, slots) = (0.5, 0.04, 0.48, 0.8, 0.03, 6)
  let taken = openFloatingOrigins(session: sid)
  let isFree = { (k: Int) in
    !taken.contains { abs($0.0 - (baseX - step * Double(k))) < 0.01 && abs($0.1 - (baseY + step * Double(k))) < 0.01 }
  }
  let k = (0..<slots).first(where: isFree) ?? taken.count % slots
  return [baseX - step * Double(k), baseY + step * Double(k), w, h]
}

func showPicker(path: String, line: String) {
  guard let sid = rexSessionID() else { log("no Rex session"); return }
  let picker = Bundle.main.url(forResource: "picker", withExtension: "sh")!.path
  let args: [String: Any] = [
    "bounds": staggeredBounds(session: sid),
    "focus": true,
    "layout": ["block": [
      "flavor": "com.superlogical.terminal.shell",
      "label": (path as NSString).lastPathComponent,
      "options": ["command": [picker, path, line], "shell": "none"],
    ]],
  ]
  let json = String(data: try! JSONSerialization.data(withJSONObject: args), encoding: .utf8)!
  _ = run(["rex", "api", "call", "-s", sid, "session.new_layer", json])
}

class Delegate: NSObject, NSApplicationDelegate {
  var idleTimer: Timer?

  func application(_ app: NSApplication, open urls: [URL]) {
    for url in urls {
      log("open \(url.absoluteString)")
      guard url.scheme == "rexopen", let (path, line) = parse(url) else { continue }
      showPicker(path: path, line: line)
    }
    scheduleQuit()
  }

  func applicationDidFinishLaunching(_ n: Notification) { scheduleQuit() }

  func scheduleQuit() {
    idleTimer?.invalidate()
    idleTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: false) { _ in NSApp.terminate(nil) }
  }
}

try? FileManager.default.createDirectory(at: supportDir, withIntermediateDirectories: true)
let delegate = Delegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.setActivationPolicy(.prohibited)
NSApplication.shared.run()
