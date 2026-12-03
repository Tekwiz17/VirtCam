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
    var received = ReceivedFrames()
    lazy var black = Feed.pixel(Feed.black)
    override init() {
        var desc: CMVideoFormatDescription?
        CMVideoFormatDescriptionCreate(allocator: nil, codecType: kCVPixelFormatType_32BGRA, width: Int32(Feed.width), height: Int32(Feed.height), extensions: nil, formatDescriptionOut: &desc)
        descriptionOfVideo = desc!
        let duration = CMTime(value: 1, timescale: 15)
        format = .init(formatDescription: desc!, maxFrameDuration: duration, minFrameDuration: duration, validFrameDurations: nil)
        super.init()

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
        guard let pixel = received.current(at: DispatchTime.now().uptimeNanoseconds) ?? black else { return }
        let pts = CMClockGetTime(CMClockGetHostTimeClock())
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 15), presentationTimeStamp: pts, decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        guard CMSampleBufferCreateForImageBuffer(allocator: nil, imageBuffer: pixel, dataReady: true, makeDataReadyCallback: nil, refcon: nil, formatDescription: descriptionOfVideo, sampleTiming: &timing, sampleBufferOut: &sample) == 0, let sample else { return }
        stream.send(sample, discontinuity: [], hostTimeInNanoseconds: UInt64(CMTimeConvertScale(pts, timescale: 1_000_000_000, method: .default).value))
    }
}
final class Input: NSObject, CMIOExtensionStreamSource {
    let output: Output
    init(output: Output) { self.output = output }
    lazy var stream = CMIOExtensionStream(localizedName: "VirtCam Input", streamID: UUID(uuidString: "0D1CD279-6708-40A9-8BDC-9159F3BA4827")!, direction: .sink, clockType: .hostTime, source: self)
    var formats: [CMIOExtensionStreamFormat] { output.formats }
    var availableProperties: Set<CMIOExtensionProperty> { [.streamActiveFormatIndex, .streamFrameDuration, .streamSinkBufferQueueSize, .streamSinkBuffersRequiredForStartup] }
    func streamProperties(forProperties properties: Set<CMIOExtensionProperty>) throws -> CMIOExtensionStreamProperties {
        let p = try output.streamProperties(forProperties: properties)
        p.sinkBufferQueueSize = 1
        p.sinkBuffersRequiredForStartup = 1
        return p
    }
    func setStreamProperties(_ properties: CMIOExtensionStreamProperties) throws {}
    var client: CMIOExtensionClient?
    var timer: DispatchSourceTimer?
    var reading = false
    var session = UUID()
    func authorizedToStartStream(for client: CMIOExtensionClient) -> Bool {
        guard client.signingID == "com.tekwiz17.VirtCam" else { return false }
        return output.queue.sync {
            guard self.client == nil || self.client == client else { return false }
            self.client = client
            return true
        }
    }
    func startStream() throws {
        output.queue.sync {
            guard let client, timer == nil else { return }
            let t = DispatchSource.makeTimerSource(queue: output.queue)
            t.schedule(deadline: .now(), repeating: .milliseconds(32))
            t.setEventHandler { [weak self] in self?.consume(client) }
            timer = t
            t.resume()
        }
    }
    func consume(_ client: CMIOExtensionClient) {
        guard !reading else { return }
        reading = true
        let id = session
        stream.consumeSampleBuffer(from: client) { sample, sequence, _, _, _ in
            self.output.queue.async {
                guard id == self.session else { return }
                self.reading = false
                guard let sample, let pixel = sample.imageBuffer else { return }
                let now = DispatchTime.now().uptimeNanoseconds
                self.output.received.update(pixel, at: now)
                self.stream.notifyScheduledOutputChanged(.init(sequenceNumber: sequence, hostTimeInNanoseconds: now))
            }
        }
    }
    func stopStream() throws {
        output.queue.sync {
            session = UUID()
            timer?.cancel(); timer = nil; client = nil; reading = false
            output.received.update(nil, at: 0)
        }
    }
}
final class Camera: NSObject, CMIOExtensionDeviceSource {
    lazy var device = CMIOExtensionDevice(localizedName: "VirtCam", deviceID: UUID(uuidString: "E2702014-C754-4E63-B0B4-8661D0CC7EDB")!, legacyDeviceID: nil, source: self)
    let output = Output()
    lazy var input = Input(output: output)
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
try service.camera.device.addStream(service.camera.input.stream)
try service.provider.addDevice(service.camera.device)
CMIOExtensionProvider.startService(provider: service.provider)
CFRunLoopRun()
