import AppKit

// Explicit hardware smoke test. Starts no stream and reads no screen pixels.
@main struct LayoutTest {
  @MainActor static func main() async throws {
    _ = NSApplication.shared
    let initial = NSScreen.layout
    let main = CGMainDisplayID()
    guard
      let output = NSScreen.screens.first(where: {
        $0.eligible && $0.localizedName.contains("Sidecar")
      }),
      initial.count == 2, let rect = initial[output.id]
    else { throw Problem("Need just main and Sidecar.") }
    let target = output.id
    print("Before", initial, "scale", output.backingScaleFactor)
    var id: ID = 0
    guard
      let desktop = GDCreateDesktop(
        UInt32(rect.width), UInt32(rect.height), UInt32(output.backingScaleFactor), &id)
    else { throw Problem("No virtual desktop") }
    defer { withExtendedLifetime(desktop) {} }
    try await Task.sleep(nanoseconds: 800_000_000)
    print("New", NSScreen.layout)
    let plan = try arranged(initial, target: target, source: id, main: main)
    print("Requested", plan)
    try applyOrigins(plan)
    try await Task.sleep(nanoseconds: 1_000_000_000)
    let actual = NSScreen.layout
    print("Actual", actual)
    for s in NSScreen.screens {
      print(s.id, s.localizedName, s.frame, s.eligible, "mirror", CGDisplayIsInMirrorSet(s.id))
    }
    var restored = initial
    restored[id] = NSScreen.layout[target]
    try applyOrigins(restored)
    try await Task.sleep(nanoseconds: 300_000_000)
    print("Restoring", NSScreen.layout)
    guard actual == plan && NSScreen.layout == restored else { throw Problem("Position mismatch") }
  }
}
