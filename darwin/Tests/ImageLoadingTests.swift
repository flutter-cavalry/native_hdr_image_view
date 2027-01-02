import Cocoa
import FlutterMacOS

private final class TrackingBitmapImageRep: NSBitmapImageRep {
  var pixelsRequested = false
  var failDecoding = false

  override var bitmapData: UnsafeMutablePointer<UInt8>? {
    precondition(!Thread.isMainThread, "Bitmap pixels must be decoded on the worker queue.")
    pixelsRequested = true
    return failDecoding ? nil : super.bitmapData
  }
}

private final class TestMessenger: NSObject, FlutterBinaryMessenger {
  var handler: FlutterBinaryMessageHandler?

  func send(onChannel channel: String, message: Data?) {}

  func send(onChannel channel: String, message: Data?, binaryReply: FlutterBinaryReply?) {}

  func setMessageHandlerOnChannel(
    _ channel: String, binaryMessageHandler handler: FlutterBinaryMessageHandler?
  ) -> FlutterBinaryMessengerConnection {
    self.handler = handler
    return 1
  }

  func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) {
    handler = nil
  }

  func update(_ arguments: [String: Any], completion: @escaping (Any?) -> Void) {
    let codec = FlutterStandardMethodCodec.sharedInstance()
    let message = codec.encode(FlutterMethodCall(methodName: "update", arguments: arguments))
    autoreleasepool {
      handler!(message) { reply in
        precondition(Thread.isMainThread)
        completion(reply.flatMap { codec.decodeEnvelope($0) })
      }
    }
  }
}

@main
enum ImageLoadingTests {
  static func main() throws {
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: 2, pixelsHigh: 3, bitsPerSample: 8,
      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
      bytesPerRow: 0, bitsPerPixel: 0)!
    let data = bitmap.representation(using: .png, properties: [:])!
    for failDecoding in [false, true] {
      let tracked = TrackingBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: 2, pixelsHigh: 3, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
      tracked.failDecoding = failDecoding
      let image = NSImage(size: tracked.size)
      image.addRepresentation(tracked)
      var preparationCompleted = false
      DispatchQueue.global(qos: .userInitiated).async {
        precondition(image.prepareBitmapRepresentations() == !failDecoding)
        precondition(tracked.pixelsRequested, "Preparation must materialize bitmap pixels.")
        precondition(
          image.representations.first === tracked, "Keep the original HDR representation.")
        DispatchQueue.main.async { preparationCompleted = true }
      }
      wait { preparationCompleted }
    }
    let path = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString + ".png")
    try data.write(to: path)
    defer { try! FileManager.default.removeItem(at: path) }

    let messenger = TestMessenger()
    let factory = NativeHdrImageViewFactory(messenger: messenger)
    var view: NSView? = autoreleasepool {
      factory.create(withViewIdentifier: 1, arguments: ["imagePath": path.path])
    }
    var replies = 0
    for _ in 0..<2 {
      messenger.update(["imagePath": path.path]) { result in
        let dimensions = result as! [String: Double]
        precondition(dimensions["width"] == 2 && dimensions["height"] == 3)
        replies += 1
      }
    }
    precondition(replies == 0, "File loading must not complete synchronously.")
    wait { replies == 2 }

    var invalidCompleted = false
    messenger.update(["imageBytes": FlutterStandardTypedData(bytes: Data([0, 1, 2]))]) {
      result in
      precondition((result as? FlutterError)?.code == "invalid_image")
      invalidCompleted = true
    }
    precondition(!invalidCompleted, "Byte decoding must not complete synchronously.")
    wait { invalidCompleted }

    var replacedCompleted = false
    messenger.update(["imageBytes": FlutterStandardTypedData(bytes: data)]) { result in
      precondition(result == nil)
      replacedCompleted = true
    }
    messenger.update([:]) { result in precondition(result == nil) }
    precondition(replacedCompleted, "Replacing a source must settle pending calls.")

    var disposedCompleted = false
    messenger.update(["imagePath": path.path]) { result in
      precondition(result == nil)
      disposedCompleted = true
    }
    precondition(view != nil)
    view = nil
    precondition(disposedCompleted, "Disposal must settle pending calls.")
    print(
      "ImageLoading: worker pixel decoding, asynchronous loading, errors, replacement, and disposal passed."
    )
  }

  private static func wait(until complete: () -> Bool) {
    let deadline = Date().addingTimeInterval(5)
    while !complete() && Date() < deadline {
      RunLoop.main.run(until: Date().addingTimeInterval(0.01))
    }
    precondition(complete(), "Image loading timed out.")
  }
}
