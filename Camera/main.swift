import Foundation
import CoreMediaIO
import CoreMedia
import CoreVideo
import CoreImage

final class Output: NSObject, CMIOExtensionStreamSource {
    let format: CMIOExtensionStreamFormat
    let descriptionOfVideo: CMVideoFormatDescription
    lazy var stream = CMIOExtensionStream(localizedName: "VirtCam Video", streamID: UUID(uuidString: "9344467D-D234-4579-92E5-F74350945219")!, direction: .source, clockType: .hostTime, source: self)
    let queue = DispatchQueue(label: "VirtCam.output")
    var clients = 0
    var timer: DispatchSourceTimer?
    var pool: CVPixelBufferPool?
    override init() {
        var desc: CMVideoFormatDescription?
        CMVideoFormatDescriptionCreate(allocator: nil, codecType: kCVPixelFormatType_32BGRA, width: Int32(Feed.width), height: Int32(Feed.height), extensions: nil, formatDescriptionOut: &desc)
        descriptionOfVideo = desc!
        let duration = CMTime(value: 1, timescale: 15)
        format = .init(formatDescription: desc!, maxFrameDuration: duration, minFrameDuration: duration, validFrameDurations: nil)
        super.init()
        let attrs: [String: Any] = [kCVPixelBufferWidthKey as String: Feed.width, kCVPixelBufferHeightKey as String: Feed.height, kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any]]
        CVPixelBufferPoolCreate(nil, nil, attrs as CFDictionary, &pool)
    }
    var formats: [CMIOExtensionStreamFormat] { [format] }
    var availableProperties: Set<CMIOExtensionProperty> { [.streamActiveFormatIndex, .streamFrameDuration] }
    func streamProperties(forProperties properties: Set<CMIOExtensionProperty>) throws -> CMIOExtensionStreamProperties {
        let p = CMIOExtensionStreamProperties(dictionary: [:])
        p.activeFormatIndex = 0
        p.frameDuration = CMTime(value: 1, timescale: 15)
        return p
    }
    func setStreamProperties(_ properties: CMIOExtensionStreamProperties) throws {}
    func authorizedToStartStream(for client: CMIOExtensionClient) -> Bool { true }
    func startStream() throws {
        queue.sync {
            clients += 1
            guard timer == nil else { return }
            let t = DispatchSource.makeTimerSource(queue: queue)
            t.schedule(deadline: .now(), repeating: .nanoseconds(1_000_000_000/15))
            t.setEventHandler { [weak self] in autoreleasepool { self?.frame() } }
            timer = t
            t.resume()
        }
    }
    func stopStream() throws {
        queue.sync {
            clients = max(0, clients - 1)
            if clients == 0 { timer?.cancel(); timer = nil }
        }
    }
    func frame() {
        var pixel: CVPixelBuffer?
        guard let pool, CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pixel) == 0, let pixel else { return }
        Feed.context.render(Feed.read(), to: pixel, bounds: Feed.bounds, colorSpace: Feed.space)
        let pts = CMClockGetTime(CMClockGetHostTimeClock())
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 15), presentationTimeStamp: pts, decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        guard CMSampleBufferCreateForImageBuffer(allocator: nil, imageBuffer: pixel, dataReady: true, makeDataReadyCallback: nil, refcon: nil, formatDescription: descriptionOfVideo, sampleTiming: &timing, sampleBufferOut: &sample) == 0, let sample else { return }
        stream.send(sample, discontinuity: [], hostTimeInNanoseconds: UInt64(CMTimeConvertScale(pts, timescale: 1_000_000_000, method: .default).value))
    }
}
final class Camera: NSObject, CMIOExtensionDeviceSource {
    lazy var device = CMIOExtensionDevice(localizedName: "VirtCam", deviceID: UUID(uuidString: "E2702014-C754-4E63-B0B4-8661D0CC7EDB")!, legacyDeviceID: nil, source: self)
    let output = Output()
    var availableProperties: Set<CMIOExtensionProperty> { [.deviceModel] }
    func deviceProperties(forProperties properties: Set<CMIOExtensionProperty>) throws -> CMIOExtensionDeviceProperties {
        let p = CMIOExtensionDeviceProperties(dictionary: [:]); p.model = "VirtCam"; return p
    }
    func setDeviceProperties(_ properties: CMIOExtensionDeviceProperties) throws {}
}
final class Provider: NSObject, CMIOExtensionProviderSource {
    lazy var provider = CMIOExtensionProvider(source: self, clientQueue: nil)
    let camera = Camera()
    func connect(to client: CMIOExtensionClient) throws {}
    func disconnect(from client: CMIOExtensionClient) {}
    var availableProperties: Set<CMIOExtensionProperty> { [.providerManufacturer] }
    func providerProperties(forProperties properties: Set<CMIOExtensionProperty>) throws -> CMIOExtensionProviderProperties {
        let p = CMIOExtensionProviderProperties(dictionary: [:]); p.manufacturer = "VirtCam"; return p
    }
    func setProviderProperties(_ properties: CMIOExtensionProviderProperties) throws {}
}
let service = Provider()
try service.camera.device.addStream(service.camera.output.stream)
try service.provider.addDevice(service.camera.device)
CMIOExtensionProvider.startService(provider: service.provider)
CFRunLoopRun()
