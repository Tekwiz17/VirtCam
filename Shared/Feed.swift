import Foundation
import CoreImage
import ImageIO
import UniformTypeIdentifiers

enum Feed {
    static let width = 1280, height = 720
    static let bounds = CGRect(x: 0, y: 0, width: width, height: height)
    static let black = CIImage(color: .black).cropped(to: bounds)
    static let space = CGColorSpace(name: CGColorSpace.sRGB)!
    static let context = CIContext(options: [.cacheIntermediates: false])
    static var url: URL? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "VirtCamGroup") as? String else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent("current.frame")
    }
    static func fit(_ image: CIImage) -> CIImage {
        let r = image.extent
        guard r.width > 0, r.height > 0 else { return black }
        let s = min(bounds.width/r.width, bounds.height/r.height)
        return image.transformed(by: .init(translationX: -r.minX, y: -r.minY))
            .transformed(by: .init(scaleX: s, y: s))
            .transformed(by: .init(translationX: (bounds.width-r.width*s)/2, y: (bounds.height-r.height*s)/2))
            .composited(over: black).cropped(to: bounds)
    }
    // Monotonic heartbeat and image are replaced together, so readers never see partial frames.
    static func publish(_ jpeg: Data, to url: URL) throws {
        var time = DispatchTime.now().uptimeNanoseconds.littleEndian
        var data = withUnsafeBytes(of: &time) { Data($0) }
        data.append(jpeg)
        try data.write(to: url, options: .atomic)
    }
    static func read(from url: URL? = Feed.url) -> CIImage {
        guard let url, let data = try? Data(contentsOf: url), data.count > 8 else { return black }
        let stamp = data.withUnsafeBytes { UInt64(littleEndian: $0.loadUnaligned(as: UInt64.self)) }
        let now = DispatchTime.now().uptimeNanoseconds
        guard now >= stamp, now-stamp < 1_500_000_000 else { return black }
        return CIImage(data: data.dropFirst(8)) ?? black
    }
}
