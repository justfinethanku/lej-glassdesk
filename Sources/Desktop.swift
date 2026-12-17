import AVFoundation
import AppKit
import ScreenCaptureKit

typealias ID = CGDirectDisplayID
typealias Layout = [ID: CGRect]

struct Problem: LocalizedError {
  let errorDescription: String?
  init(_ text: String) { errorDescription = text }
}

extension NSScreen {
  var id: ID {
    (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as! NSNumber).uint32Value
  }
  static func withID(_ id: ID) -> NSScreen? { screens.first { $0.id == id } }
  static var layout: Layout {
    Dictionary(uniqueKeysWithValues: screens.map { ($0.id, CGDisplayBounds($0.id)) })
  }
  var eligible: Bool {
    id != CGMainDisplayID() && CGDisplayIsBuiltin(id) == 0 && CGDisplayIsInMirrorSet(id) == 0
      && CGDisplayIsActive(id) != 0 && localizedName != "GlassDesk Workspace"
  }
}

// Use Quartz coordinates throughout the arrangement. Only the output window
// uses AppKit coordinates, read again after the arrangement takes effect.
func arranged(_ original: Layout, target: ID, source: ID, main: ID) throws -> Layout {
  guard let rect = original[target], !rect.isEmpty, original[main] != nil,
    target != main, source != 0, original[source] == nil
  else {
    throw Problem("Choose a separate, extended display.")
  }
  var result = original
  result[source] = rect
  // Touch only the outer corner of the desktop
  // with the output so normal crossings enter the workspace, never the video.
  let corner = original.values.max { a, b in
    a.maxY == b.maxY ? a.maxX < b.maxX : a.maxY < b.maxY
  }!
  result[target] = CGRect(origin: CGPoint(x: corner.maxX, y: corner.maxY), size: rect.size)
  return result
}

func applyOrigins(_ layout: Layout) throws {
  var transaction: CGDisplayConfigRef?
  guard CGBeginDisplayConfiguration(&transaction) == .success, let transaction else {
    throw Problem("Couldn’t start the temporary display layout.")
  }
  for (id, rect) in layout where CGDisplayBounds(id).origin != rect.origin {
    guard CGDisplayIsActive(id) != 0,
      CGConfigureDisplayOrigin(transaction, id, Int32(rect.origin.x), Int32(rect.origin.y))
        == .success
    else {
      CGCancelDisplayConfiguration(transaction)
      throw Problem("Couldn’t position the displays. Reconnect Sidecar and try again.")
    }
  }
  guard CGCompleteDisplayConfiguration(transaction, .forAppOnly) == .success else {
    throw Problem("macOS declined the temporary display layout.")
  }
}

enum Flip: Int, CaseIterable {
  case horizontal, vertical
  var title: String { self == .horizontal ? "Left ↔ Right" : "Top ↕ Bottom" }
  var transform: CGAffineTransform {
    CGAffineTransform(scaleX: self == .horizontal ? -1 : 1, y: self == .vertical ? -1 : 1)
  }
  func apply(to layer: CALayer) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    layer.setAffineTransform(transform)
    CATransaction.commit()
  }
}

func captureOptions(width: Int, height: Int) -> SCStreamConfiguration {
  let c = SCStreamConfiguration()
  c.width = width
  c.height = height
  c.minimumFrameInterval = CMTime(value: 1, timescale: 60)
  c.pixelFormat = kCVPixelFormatType_32BGRA
  c.queueDepth = 3
  c.showsCursor = true
  c.capturesAudio = false
  c.captureResolution = .best
  return c
}

final class Feed: NSObject, SCStreamOutput, SCStreamDelegate {
  let queue = DispatchQueue(label: "GlassDesk.video", qos: .userInteractive)
  let renderer: AVSampleBufferVideoRenderer
  var failed: ((String) -> Void)?
  var firstFrame: (() -> Void)?
  private var sentFirst = false
  init(_ layer: AVSampleBufferDisplayLayer) { renderer = layer.sampleBufferRenderer }
  func stream(_ stream: SCStream, didStopWithError error: Error) {
    DispatchQueue.main.async { self.failed?(error.localizedDescription) }
  }
  func stream(
    _ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType
  ) {
    guard type == .screen, sample.isValid, sample.imageBuffer != nil,
      let frames = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false)
        as? [[SCStreamFrameInfo: Any]], let status = frames.first?[.status] as? Int,
      status == SCFrameStatus.complete.rawValue
    else { return }
    enqueue(sample)
  }
  func enqueue(_ sample: CMSampleBuffer) {
    if renderer.status == .failed {
      DispatchQueue.main.async { self.failed?("The video stopped. Please restart GlassDesk.") }
      return
    }
    guard renderer.isReadyForMoreMediaData else { return }
    if let items = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true),
      CFArrayGetCount(items) > 0
    {
      let flags = unsafeBitCast(CFArrayGetValueAtIndex(items, 0), to: CFMutableDictionary.self)
      CFDictionarySetValue(
        flags, Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
        Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
    }
    renderer.enqueue(sample)
    if !sentFirst {
      sentFirst = true
      DispatchQueue.main.async { self.firstFrame?() }
    }
  }
}

final class Projection {
  let window: NSWindow
  let video = AVSampleBufferDisplayLayer()
  init(frame: CGRect, flip: Flip) {
    window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.backgroundColor = .black
    window.hasShadow = false
    window.ignoresMouseEvents = true
    window.collectionBehavior = [
      .canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle,
    ]
    window.level = .screenSaver
    window.setFrame(frame, display: false)
    let view = window.contentView!
    view.wantsLayer = true
    video.frame = view.bounds
    video.videoGravity = .resizeAspect
    flip.apply(to: video)
    view.layer!.addSublayer(video)
  }
}
