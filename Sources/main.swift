import AVFoundation
import AppKit
import ScreenCaptureKit

@MainActor func selfTest() throws {
  func require(_ ok: Bool, _ message: String) throws {
    if !ok { throw Problem(message) }
  }
  let main = CGRect(x: 0, y: 0, width: 5120, height: 1440)
  let size = CGSize(width: 1180, height: 820)
  for origin in [
    CGPoint(x: -1180, y: 0), CGPoint(x: 5120, y: 100), CGPoint(x: 600, y: -820),
    CGPoint(x: 0, y: 1440),
  ] {
    let target = CGRect(origin: origin, size: size)
    let initial: Layout = [1: main, 2: target]
    let plan = try arranged(initial, target: 2, source: 3, main: 1)
    try require(plan[1] == main && plan[3] == target, "Incorrect source placement")
    try require(
      plan[2]!.minX == (target.maxY > main.maxY ? target.maxX : main.maxX),
      "Output corner misaligned")
    try require(!plan[2]!.intersects(main) && !plan[2]!.intersects(target), "Output overlaps")
  }
  let invalid: Layout = [1: main]
  try require(
    (try? arranged(invalid, target: 1, source: 2, main: 1)) == nil, "Main display accepted")
  try require(
    (try? arranged(invalid, target: 2, source: 3, main: 1)) == nil, "Missing display accepted")
  print("PASS  four desktop positions and main/missing display guards")
  for f in Flip.allCases {
    let layer = CALayer()
    layer.frame = CGRect(origin: .zero, size: size)
    let root = CALayer()
    root.frame = layer.frame
    root.addSublayer(layer)
    f.apply(to: layer)
    for x in [0.5, 63.0, 589.5, 1179.5] {
      for y in [0.5, 409.5, 819.5] {
        let point = CGPoint(x: x, y: y)
        let image = root.convert(point, from: layer)
        let glass = CGPoint(
          x: f == .horizontal ? size.width - image.x : image.x,
          y: f == .vertical ? size.height - image.y : image.y)
        try require(glass == point && image != point, "Reflected cursor mismatch")
      }
    }
  }
  print("PASS  24 cursor positions through both reflections using Core Animation")
  let cfg = captureOptions(width: 2360, height: 1640)
  try require(
    cfg.showsCursor && !cfg.capturesAudio && cfg.width == 2360 && cfg.height == 1640,
    "Wrong capture options")
  let layer = AVSampleBufferDisplayLayer()
  let sink = Feed(layer)
  var image: CVPixelBuffer?
  let attrs = [kCVPixelBufferIOSurfacePropertiesKey as String: [:]] as CFDictionary
  guard
    CVPixelBufferCreate(nil, 640, 360, kCVPixelFormatType_32BGRA, attrs, &image)
      == kCVReturnSuccess,
    let image
  else { throw Problem("Couldn't create synthetic image") }
  CVPixelBufferLockBaseAddress(image, [])
  memset(CVPixelBufferGetBaseAddress(image), 0xff, CVPixelBufferGetDataSize(image))
  CVPixelBufferUnlockBaseAddress(image, [])
  var format: CMVideoFormatDescription?
  CMVideoFormatDescriptionCreateForImageBuffer(
    allocator: nil, imageBuffer: image, formatDescriptionOut: &format)
  var sample: CMSampleBuffer?
  var timing = CMSampleTimingInfo(
    duration: CMTime(value: 1, timescale: 60), presentationTimeStamp: .zero,
    decodeTimeStamp: .invalid)
  guard let format,
    CMSampleBufferCreateReadyWithImageBuffer(
      allocator: nil, imageBuffer: image, formatDescription: format,
      sampleTiming: &timing, sampleBufferOut: &sample) == noErr, let sample
  else { throw Problem("Synthetic sample failed") }
  sink.enqueue(sample)
  let flags =
    CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[String: Any]]
  try require(
    flags?.first?[kCMSampleAttachmentKey_DisplayImmediately as String] as? Bool == true
      && sink.renderer.status != .failed, "Video submit failed")
  print("PASS  cursor enabled, no audio, synthetic video frame submitted for immediate display")
  try require(GDVirtualSupported(), "Virtual desktop unavailable")
  print("PASS  runtime virtual display interfaces present")
  print(
    "Displays:",
    NSScreen.screens.map { "\($0.localizedName) \(CGDisplayBounds($0.id)) eligible=\($0.eligible)" }
  )
}

MainActor.assumeIsolated {
  if CommandLine.arguments.contains("--self-test") {
    do { try selfTest() } catch {
      print("FAIL", error.localizedDescription)
      exit(1)
    }
  } else {
    let app = NSApplication.shared
    let delegate = Controller()
    app.setActivationPolicy(.regular)
    app.delegate = delegate
    app.run()
  }
}
