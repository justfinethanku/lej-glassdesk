import AppKit
import ScreenCaptureKit

@MainActor final class Controller: NSObject, NSApplicationDelegate {
  let panel = NSWindow(
    contentRect: NSRect(x: 0, y: 0, width: 466, height: 360),
    styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
  let tray = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
  let stateLabel = NSTextField(labelWithString: "")
  let dot = NSImageView()
  let displays = NSPopUpButton()
  let flip = NSSegmentedControl(
    labels: Flip.allCases.map(\.title), trackingMode: .selectOne, target: nil, action: nil)
  let action = NSButton(title: "Start", target: nil, action: nil)
  let status = NSTextField(wrappingLabelWithString: "")
  let check = NSButton(title: "Check Clicks", target: nil, action: nil)
  var session: UUID?
  var startTask: Task<Void, Never>?
  var old: Layout = [:], expected: Layout = [:]
  var desktop: NSObject?
  var source: ID = 0
  var output: Projection?
  var feed: Feed?
  var stream: SCStream?
  var received = false
  var timer: Timer?
  var card: NSWindow?
  var axis: Flip { Flip(rawValue: flip.selectedSegment) ?? .horizontal }
  var selected: ID? { (displays.selectedItem?.representedObject as? NSNumber)?.uint32Value }

  func applicationDidFinishLaunching(_ notification: Notification) {
    setupControls()
    NotificationCenter.default.addObserver(
      self, selector: #selector(changed),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(stopFromMenu),
      name: NSWorkspace.willSleepNotification, object: nil)
    refresh()
    showPanel()
  }
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
  func applicationWillTerminate(_ notification: Notification) { stop() }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
    showPanel()
    return true
  }
  @objc func changed() {
    if session == nil { refresh() }
  }
  func refresh() {
    let previous = selected
    displays.removeAllItems()
    let options = NSScreen.screens.filter { $0.eligible }
    func isSidecar(_ screen: NSScreen) -> Bool {
      screen.localizedName.localizedCaseInsensitiveContains("Sidecar")
        || screen.localizedName.localizedCaseInsensitiveContains("iPad")
    }
    let preferred = options.first(where: isSidecar)?.id
    for screen in options {
      let bounds = CGDisplayBounds(screen.id)
      let name = screen.localizedName.replacingOccurrences(of: " (AirPlay)", with: "")
      let label = "\(name)  ·  \(Int(bounds.width)) × \(Int(bounds.height))"
      let entry = NSMenuItem(title: label, action: nil, keyEquivalent: "")
      entry.representedObject = NSNumber(value: screen.id)
      displays.menu?.addItem(entry)
    }
    if let desired = options.contains(where: { $0.id == previous }) ? previous : preferred,
      let index = options.firstIndex(where: { $0.id == desired })
    {
      displays.selectItem(at: index)
    }
    let ready = selected != nil
    if !ready { displays.addItem(withTitle: "Waiting for an extended display") }
    action.isEnabled = ready && GDVirtualSupported()
    displays.isEnabled = ready
    updateState(
      !GDVirtualSupported() ? "Unavailable" : ready ? "Ready" : "Waiting",
      color: ready && GDVirtualSupported() ? .systemBlue : .systemOrange)
    status.stringValue =
      !GDVirtualSupported()
      ? "This version of macOS doesn’t support the temporary workspace."
      : ready
        ? "Move your windows off the display before starting. GlassDesk temporarily rearranges displays and saves no video."
        : "Connect your iPad with Sidecar and choose Use as Extended Display. It will appear here automatically."
  }
  @objc func changeAxis() {
    UserDefaults.standard.set(axis.rawValue, forKey: "flipAxis")
    if let output { axis.apply(to: output.video) }
  }
  @objc func stopFromMenu() { stop() }
  @objc func toggle() {
    if session != nil {
      stop()
      return
    }
    guard let id = selected, let screen = NSScreen.withID(id), screen.eligible else {
      refresh()
      return
    }
    if !CGPreflightScreenCaptureAccess() {
      let alert = NSAlert()
      alert.messageText = "Allow local screen capture?"
      alert.informativeText =
        "GlassDesk needs macOS Screen Recording access to flip the temporary workspace. This is a broad permission. Nothing is saved or sent over the network by GlassDesk. macOS may ask you to quit and reopen."
      alert.addButton(withTitle: "Cancel")
      alert.addButton(withTitle: "Ask macOS")
      guard alert.runModal() == .alertSecondButtonReturn else { return }
      if !CGRequestScreenCaptureAccess() {
        status.stringValue =
          "Allow GlassDesk in Privacy & Security → Screen & System Audio Recording. Quit and reopen the app, then start again."
        return
      }
    }
    guard NSScreen.withID(id)?.eligible == true else {
      refresh()
      return
    }
    let key = UUID()
    session = key
    displays.isEnabled = false
    updateState("Starting", color: .systemOrange)
    status.stringValue = "Preparing the workspace…"
    startTask = Task {
      do { try await start(id, key) } catch {
        if session == key { stop(error.localizedDescription) }
      }
    }
  }

  func start(_ target: ID, _ key: UUID) async throws {
    try Task.checkCancellation()
    old = NSScreen.layout
    guard let bounds = old[target], let screen = NSScreen.withID(target), screen.eligible,
      !old.keys.contains(where: { CGDisplayIsInMirrorSet($0) != 0 })
    else {
      throw Problem("Use extended displays only. Turn off desktop duplication first.")
    }
    let main = CGMainDisplayID()
    let scale: UInt32 = screen.backingScaleFactor >= 2 ? 2 : 1
    let w = UInt32(bounds.width)
    let h = UInt32(bounds.height)
    var id: ID = 0
    desktop = GDCreateDesktop(w, h, scale, &id)
    guard desktop != nil, id != 0, old[id] == nil else {
      throw Problem("macOS couldn’t create the virtual desktop. Try reconnecting Sidecar.")
    }
    source = id
    for _ in 0..<40 {
      try await Task.sleep(nanoseconds: 100_000_000)
      if NSScreen.withID(id) != nil && CGDisplayBounds(id).size == bounds.size { break }
    }
    guard CGDisplayBounds(id).size == bounds.size, CGMainDisplayID() == main,
      Set(NSScreen.layout.keys) == Set(old.keys).union([id])
    else {
      throw Problem("The temporary desktop didn’t match the iPad. Reconnect Sidecar and try again.")
    }
    expected = try arranged(old, target: target, source: id, main: main)
    try applyOrigins(expected)
    for _ in 0..<25 {
      try await Task.sleep(nanoseconds: 100_000_000)
      if NSScreen.layout == expected
        && NSScreen.withID(target)?.frame.origin.x == expected[target]?.minX
      {
        break
      }
    }
    guard NSScreen.layout == expected, let out = NSScreen.withID(target), out.eligible,
      CGDisplayIsInMirrorSet(id) == 0
    else {
      throw Problem(
        "macOS didn’t keep the requested display positions. Stopped to protect pointer alignment.")
    }
    let content = try await SCShareableContent.excludingDesktopWindows(
      false, onScreenWindowsOnly: true)
    try Task.checkCancellation()
    guard let src = content.displays.first(where: { $0.displayID == id }),
      NSScreen.layout == expected
    else {
      throw Problem("The workspace isn’t available for capture. Check Screen Recording access.")
    }
    let filter = SCContentFilter(display: src, excludingWindows: [])
    filter.includeMenuBar = true
    let cfg = captureOptions(width: Int(w * scale), height: Int(h * scale))
    let projection = Projection(frame: out.frame, flip: axis)
    output = projection
    let sink = Feed(projection.video)
    feed = sink
    sink.failed = { [weak self] reason in if self?.session == key { self?.stop(reason) } }
    sink.firstFrame = { [weak self] in
      guard let self, self.session == key, NSScreen.layout == self.expected else { return }
      self.received = true
      projection.window.orderFrontRegardless()
      self.check.isEnabled = true
      self.updateState("Live", color: .systemGreen)
      self.status.stringValue =
        "Drag windows across the usual display edge. Close this panel to keep mirroring, or stop from the menu bar."
    }
    let capture = SCStream(filter: filter, configuration: cfg, delegate: sink)
    stream = capture
    try capture.addStreamOutput(sink, type: .screen, sampleHandlerQueue: sink.queue)
    let limit = Date().addingTimeInterval(6)
    timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
      Task { @MainActor in
        guard let self, self.session == key else { return }
        if NSScreen.layout != self.expected || CGDisplayIsInMirrorSet(id) != 0
          || CGDisplayIsInMirrorSet(target) != 0
        {
          self.stop("Displays changed. Restart when Sidecar is ready.")
        } else if !self.received && Date() > limit {
          self.stop("No video arrived. Check Screen Recording access and restart.")
        }
      }
    }
    try await capture.startCapture()
    if session != key { try? await capture.stopCapture() }
  }

  func stop(_ reason: String? = nil) {
    guard session != nil else { return }
    session = nil
    startTask?.cancel()
    startTask = nil
    timer?.invalidate()
    timer = nil
    card?.orderOut(nil)
    card = nil
    output?.window.orderOut(nil)
    stream?.stopCapture(completionHandler: nil)
    stream = nil
    feed = nil
    output = nil
    received = false
    var message = reason
    if !expected.isEmpty && NSScreen.layout == expected, let id = selected,
      let parked = expected[id]
    {
      var restored = old
      restored[source] = parked
      do { try applyOrigins(restored) } catch {
        message = "Quit GlassDesk to reset the temporary display layout."
      }
    }
    desktop = nil
    source = 0
    expected = [:]
    old = [:]
    check.isEnabled = false
    refresh()
    if let message {
      status.stringValue = message
      let alert = NSAlert()
      alert.messageText = "GlassDesk stopped"
      alert.informativeText = message
      showPanel()
      alert.beginSheetModal(for: panel)
    }
  }
  @objc func testCard() {
    guard let screen = NSScreen.withID(source) else { return }
    card?.orderOut(nil)
    let size = CGSize(width: min(600, screen.visibleFrame.width - 40), height: 280)
    let rect = NSRect(
      x: screen.visibleFrame.midX - size.width / 2, y: screen.visibleFrame.midY - size.height / 2,
      width: size.width, height: size.height)
    let window = NSWindow(
      contentRect: rect, styleMask: [.titled, .closable], backing: .buffered, defer: false,
      screen: nil)
    window.isReleasedWhenClosed = false
    window.title = "GlassDesk   •   Click each corner, then drag this title bar"
    let label = NSTextField(labelWithString: "ABC   →   123")
    label.font = .systemFont(ofSize: 32, weight: .semibold)
    label.alignment = .center
    label.frame = NSRect(x: 0, y: 117, width: size.width, height: 48)
    window.contentView!.addSubview(label)
    for (i, name) in ["1  Top left", "2  Top right", "3  Bottom left", "4  Bottom right"]
      .enumerated()
    {
      let b = NSButton(title: name, target: self, action: #selector(hit(_:)))
      b.frame = NSRect(
        x: i % 2 == 0 ? 16 : size.width - 186, y: i < 2 ? 208 : 16, width: 170, height: 56)
      window.contentView!.addSubview(b)
    }
    card = window
    window.setFrameOrigin(rect.origin)
    window.makeKeyAndOrderFront(nil)
  }
  @objc func hit(_ button: NSButton) {
    button.title = "✓ " + button.title
    button.isEnabled = false
  }
}
