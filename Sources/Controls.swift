import AppKit

// Keep the same commands available from the panel, Dock and menu bar.
extension Controller {
  @objc func showPanel() {
    if panel.isMiniaturized { panel.deminiaturize(nil) }
    if panel.screen?.id != CGMainDisplayID(), let main = NSScreen.withID(CGMainDisplayID()) {
      let frame = main.visibleFrame
      panel.setFrameOrigin(
        NSPoint(x: frame.midX - panel.frame.width / 2, y: frame.midY - panel.frame.height / 2))
    }
    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
  }

  @objc func runFromMenu() {
    if session == nil { showPanel() }
    toggle()
  }

  @objc func showTest() {
    NSApp.activate(ignoringOtherApps: true)
    testCard()
  }

  func commands(quit: Bool) -> NSMenu {
    let menu = NSMenu()
    menu.autoenablesItems = false
    func add(_ title: String, _ selector: Selector, _ symbol: String, enabled: Bool = true) {
      let item = menu.addItem(withTitle: title, action: selector, keyEquivalent: "")
      item.target = self
      item.isEnabled = enabled
      item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
    }
    let live = session != nil
    add("Show GlassDesk", #selector(showPanel), "macwindow")
    menu.addItem(.separator())
    add(
      live ? "Stop Mirroring" : "Start Mirroring", #selector(runFromMenu),
      live ? "stop.fill" : "play.fill", enabled: action.isEnabled)
    add("Check Clicks", #selector(showTest), "cursorarrow.click", enabled: received)
    if quit {
      menu.addItem(.separator())
      menu.addItem(
        withTitle: "Quit GlassDesk", action: #selector(NSApplication.terminate(_:)),
        keyEquivalent: "q"
      ).target = NSApp
    }
    return menu
  }

  func applicationDockMenu(_ sender: NSApplication) -> NSMenu? { commands(quit: false) }

  func updateState(_ name: String, color: NSColor) {
    stateLabel.stringValue = name
    dot.contentTintColor = color
    let live = session != nil
    action.title = live ? "Stop Mirroring" : "Start Mirroring"
    action.image = NSImage(
      systemSymbolName: live ? "stop.fill" : "play.fill", accessibilityDescription: nil)
    action.imagePosition = .imageLeading
    action.bezelColor = live ? .systemRed : .systemBlue
    let glyph = received ? "rectangle.on.rectangle.fill" : "rectangle.on.rectangle"
    tray.button?.image = NSImage(
      systemSymbolName: glyph, accessibilityDescription: "GlassDesk, " + name)
    tray.button?.toolTip = "GlassDesk · " + name
    tray.menu = commands(quit: true)
  }

  func setupControls() {
    let menu = NSMenu()
    let sub = NSMenu()
    let item = NSMenuItem()
    menu.addItem(item)
    item.submenu = sub
    sub.addItem(
      withTitle: "About GlassDesk",
      action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
    sub.addItem(.separator())
    sub.addItem(withTitle: "Show GlassDesk", action: #selector(showPanel), keyEquivalent: "1")
      .target = self
    sub.addItem(withTitle: "Stop Mirroring", action: #selector(stopFromMenu), keyEquivalent: ".")
      .target = self
    sub.addItem(
      withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
    sub.addItem(.separator())
    sub.addItem(
      withTitle: "Quit GlassDesk", action: #selector(NSApplication.terminate(_:)),
      keyEquivalent: "q")
    NSApp.mainMenu = menu
    panel.title = "GlassDesk"
    panel.titleVisibility = .hidden
    panel.titlebarAppearsTransparent = true
    panel.isReleasedWhenClosed = false
    panel.isMovableByWindowBackground = true
    panel.center()
    let container = NSVisualEffectView()
    container.material = .sidebar
    container.state = .active
    container.frame = panel.contentView!.bounds
    panel.contentView = container
    func put(_ view: NSView, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
      view.frame = NSRect(x: x, y: y, width: w, height: h)
      container.addSubview(view)
    }
    func text(_ string: String, _ size: CGFloat, _ weight: NSFont.Weight = .regular) -> NSTextField
    {
      let label = NSTextField(labelWithString: string)
      label.font = .systemFont(ofSize: size, weight: weight)
      return label
    }
    let icon = NSImageView(image: NSApp.applicationIconImage)
    icon.imageScaling = .scaleProportionallyUpOrDown
    put(icon, 16, 272, 76, 76)
    put(text("GlassDesk", 24, .bold), 100, 308, 208, 32)
    let hint = text("Teleprompter display", 13)
    hint.textColor = .secondaryLabelColor
    put(hint, 101, 287, 210, 20)
    stateLabel.font = .systemFont(ofSize: 13, weight: .medium)
    stateLabel.alignment = .right
    put(stateLabel, 326, 301, 102, 20)
    dot.image = NSImage(systemSymbolName: "circle.fill", accessibilityDescription: nil)
    put(dot, 432, 306, 10, 10)

    let box = NSBox()
    box.titlePosition = .noTitle
    box.boxType = .custom
    box.cornerRadius = 14
    box.fillColor = .controlBackgroundColor.withAlphaComponent(0.55)
    box.borderColor = .separatorColor
    box.borderWidth = 0.5
    put(box, 24, 144, 418, 116)
    let divider = NSBox()
    divider.boxType = .separator
    put(divider, 40, 201, 386, 1)
    put(text("Display", 13, .medium), 42, 219, 90, 22)
    put(text("Flip", 13, .medium), 42, 161, 90, 22)
    displays.setAccessibilityLabel("Output display")
    displays.toolTip = "Select the iPad connected through Sidecar."
    put(displays, 144, 215, 284, 32)
    flip.selectedSegment =
      Flip(rawValue: UserDefaults.standard.integer(forKey: "flipAxis"))?.rawValue ?? 0
    flip.target = self
    flip.action = #selector(changeAxis)
    flip.setAccessibilityLabel("Direction to flip the picture")
    flip.segmentDistribution = .fillEqually
    flip.toolTip = "Use Left ↔ Right for the usual mount. Switch if the reflection is upside down."
    put(flip, 144, 157, 284, 32)
    status.font = .systemFont(ofSize: 13)
    status.textColor = .secondaryLabelColor
    status.maximumNumberOfLines = 3
    put(status, 26, 74, 412, 54)
    check.controlSize = .large
    check.target = self
    check.action = #selector(testCard)
    check.image = NSImage(systemSymbolName: "cursorarrow.click", accessibilityDescription: nil)
    check.imagePosition = .imageLeading
    check.toolTip = "Open four click targets on the mirrored desktop."
    check.isEnabled = false
    put(check, 19, 17, 176, 44)
    action.target = self
    action.action = #selector(toggle)
    action.controlSize = .large
    action.keyEquivalent = "\r"
    put(action, 237, 17, 210, 44)
  }
}
