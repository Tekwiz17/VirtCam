import AppKit
import AVFoundation
import ScreenCaptureKit
import SystemExtensions
import UniformTypeIdentifiers
import SwiftUI

final class Capture: NSObject, SCStreamOutput, SCStreamDelegate {
    var image: CIImage?
    var ended: ((Error) -> Void)?
    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard sample.isValid, let details = (CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first,
              let status = details[.status] as? Int else { return }
        if status == SCFrameStatus.idle.rawValue { return }
        guard status == SCFrameStatus.complete.rawValue, let pixel = sample.imageBuffer else { image = nil; return }
        image = CIImage(cvPixelBuffer: pixel)
    }
    func stream(_ stream: SCStream, didStopWithError error: Error) {
        DispatchQueue.main.async { self.ended?(error) }
    }
}

final class Studio: NSObject, ObservableObject, OSSystemExtensionRequestDelegate, SCContentSharingPickerObserver {
    enum Phase { case idle, choosing, preparing, live, paused }
    @Published var phase: Phase = .idle
    @Published var label = ""
    @Published var preview: CGImage?
    @Published var message: String?
    @Published var setup = ""
    private var activation: OSSystemExtensionRequest?
    private var generation = UUID()
    private var capture: Capture?
    private var stream: SCStream?
    private var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?
    private var movie: AVPlayerItemVideoOutput?
    private var still: CIImage?
    private var jpeg = Data()
    private var timer: Timer?
    private var feedURL: URL?
    private var pickingScreen = false
    private var external = false
    private var outgoing = Feed.black
    var cameraName: String { external ? "OBS Virtual Camera" : "VirtCam" }
    private func sendExternal(_ image: CIImage) {
        var buffer: CVPixelBuffer?
        let attrs = [kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any]] as CFDictionary
        if CVPixelBufferCreate(nil, Feed.width, Feed.height, kCVPixelFormatType_32BGRA, attrs, &buffer) == 0, let buffer {
            Feed.context.render(image, to: buffer, bounds: Feed.bounds, colorSpace: Feed.space)
            VCWriteFrame(buffer)
        }
    }

    func chooseFile(video: Bool) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = video ? [.movie] : [.image]
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            if video {
                let asset = AVURLAsset(url: url)
                guard !asset.tracks(withMediaType: .video).isEmpty else { throw failure("This file has no readable video track.") }
                let item = AVPlayerItem(asset: asset)
                let q = AVQueuePlayer()
                q.isMuted = true
                looper = AVPlayerLooper(player: q, templateItem: item)
                player = q
            } else {
                guard let image = CIImage(contentsOf: url, options: [.applyOrientationProperty: true]) else { throw failure("This image could not be opened.") }
                still = image
            }
            prepare(url.lastPathComponent)
        } catch { fail(error) }
    }
    func chooseScreen() {
        let picker = SCContentSharingPicker.shared
        var options = SCContentSharingPickerConfiguration()
        options.allowedPickerModes = [.singleWindow, .singleDisplay]
        options.excludedBundleIDs = [Bundle.main.bundleIdentifier!]
        picker.defaultConfiguration = options
        picker.add(self)
        pickingScreen = true
        picker.isActive = true
        picker.present()
    }
    private func dismissPicker() {
        guard pickingScreen else { return }
        pickingScreen = false
        SCContentSharingPicker.shared.remove(self)
        SCContentSharingPicker.shared.isActive = false
    }
    func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) {
        DispatchQueue.main.async { self.dismissPicker() }
    }
    func contentSharingPickerStartDidFailWithError(_ error: Error) {
        DispatchQueue.main.async { if self.pickingScreen { self.fail(error) } }
    }
    func contentSharingPicker(_ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter, for stream: SCStream?) {
        DispatchQueue.main.async {
            guard self.pickingScreen, self.phase == .choosing else { return }
            self.dismissPicker()
            let cfg = SCStreamConfiguration()
            let ratio = max(0.01, filter.contentRect.width / max(1, filter.contentRect.height))
            cfg.width = max(2, min(1280, Int(720 * ratio)))
            cfg.height = max(2, min(720, Int(1280 / ratio)))
            cfg.minimumFrameInterval = CMTime(value: 1, timescale: 15)
            cfg.pixelFormat = kCVPixelFormatType_32BGRA
            cfg.capturesAudio = false
            let capture = Capture()
            let id = self.generation
            capture.ended = { [weak self] error in if self?.generation == id { self?.fail(error) } }
            let s = SCStream(filter: filter, configuration: cfg, delegate: capture)
            do {
                try s.addStreamOutput(capture, type: .screen, sampleHandlerQueue: .main)
                self.capture = capture
                self.stream = s
                self.prepare(filter.style == .window ? "Window" : "Screen")
            } catch { self.fail(error) }
        }
    }
    private func prepare(_ name: String) {
        phase = .preparing
        label = name
        setup = "Connecting camera…"
        if Bundle.main.object(forInfoDictionaryKey: "VirtCamExternal") as? Bool == true {
            guard VCOpenCamera() else {
                fail(failure("This build uses OBS Virtual Camera. In OBS Studio, click Start Virtual Camera, approve its camera extension, then stop the camera and quit OBS. Return here and click Start."))
                return
            }
            external = true
            beginCapture()
            return
        }
        let req = OSSystemExtensionRequest.activationRequest(forExtensionWithIdentifier: "com.tekwiz17.VirtCam.Camera", queue: .main)
        activation = req
        req.delegate = self
        OSSystemExtensionManager.shared.submitRequest(req)
    }
    func requestNeedsUserApproval(_ request: OSSystemExtensionRequest) {
        guard activation === request else { return }
        setup = "Allow VirtCam’s camera extension in System Settings."
    }
    func request(_ request: OSSystemExtensionRequest, actionForReplacingExtension existing: OSSystemExtensionProperties, withExtension ext: OSSystemExtensionProperties) -> OSSystemExtensionRequest.ReplacementAction { .replace }
    func request(_ request: OSSystemExtensionRequest, didFailWithError error: Error) {
        guard activation === request else { return }
        fail(failure("Camera activation failed. Open VirtCam from Applications and use a signed release. " + error.localizedDescription))
    }
    func request(_ request: OSSystemExtensionRequest, didFinishWithResult result: OSSystemExtensionRequest.Result) {
        guard activation === request else { return }
        activation = nil
        guard result == .completed else { fail(failure("Restart your Mac to finish activating VirtCam.")); return }
        guard let url = Feed.url else { fail(failure("VirtCam could not open its shared camera container.")); return }
        feedURL = url
        beginCapture()
    }
    private func beginCapture() {
        let id = generation
        if let stream {
            stream.startCapture { error in DispatchQueue.main.async {
                guard self.generation == id else { return }
                if let error { self.fail(error) } else { self.live() }
            }}
        } else { live() }
    }
    private func live() {
        phase = .live
        player?.play()
        tick()
        guard phase == .live else { return }
        let t = Timer(timeInterval: 1/15, repeats: true) { [weak self] _ in self?.tick() }
        timer = t
        RunLoop.main.add(t, forMode: .common)
    }
    private func tick() {
        if phase == .paused && external { sendExternal(Feed.black); return }
        guard phase == .live else { return }
        var image = capture?.image
        if let still, preview == nil { image = still }
        if let item = player?.currentItem {
            if item.status == .failed { fail(item.error ?? failure("Video playback failed.")); return }
            if movie == nil || !item.outputs.contains(where: { $0 === movie }) {
                let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
                item.add(output)
                movie = output
            }
            if let movie, let p = movie.copyPixelBuffer(forItemTime: item.currentTime(), itemTimeForDisplay: nil) {
                let track = item.asset.tracks(withMediaType: .video).first
                image = CIImage(cvPixelBuffer: p).transformed(by: track?.preferredTransform ?? .identity)
            }
        }
        if capture != nil && image == nil { jpeg = Data(); preview = nil; outgoing = Feed.black }
        if let image {
            let fitted = Feed.fit(image)
            outgoing = fitted
            if !external {
                guard let encoded = Feed.context.jpegRepresentation(of: fitted, colorSpace: Feed.space, options: [:]) else { fail(failure("The camera frame could not be encoded.")); return }
                jpeg = encoded
            }
            preview = Feed.context.createCGImage(fitted, from: Feed.bounds)
        }
        if external { sendExternal(outgoing) }
        else if let url = feedURL { do { try Feed.publish(jpeg, to: url) } catch { fail(error) } }
    }
    func togglePause() {
        if phase == .live {
            phase = .paused
            player?.pause()
            preview = nil
            jpeg = Data()
            capture?.image = nil
            outgoing = Feed.black
            if external { sendExternal(Feed.black) }
            do { if let feedURL { try Feed.publish(Data(), to: feedURL) } } catch { fail(error) }
        } else if phase == .paused {
            phase = .live
            player?.play()
            tick()
        }
    }
    func stop() {
        generation = UUID()
        activation = nil
        if external { VCCloseCamera(); external = false }
        outgoing = Feed.black
        dismissPicker()
        timer?.invalidate(); timer = nil
        player?.pause(); player = nil; movie = nil; looper = nil
        capture?.ended = nil
        stream?.stopCapture(completionHandler: { _ in })
        stream = nil; capture = nil; still = nil
        if let feedURL { try? FileManager.default.removeItem(at: feedURL) }
        feedURL = nil; jpeg = Data(); preview = nil; label = ""; phase = .idle
    }
    func fail(_ error: Error) { stop(); message = error.localizedDescription }
    private func failure(_ message: String) -> NSError {
        NSError(domain: "VirtCam", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
