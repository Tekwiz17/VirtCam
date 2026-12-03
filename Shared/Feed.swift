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
    static func fit(_ image: CIImage) -> CIImage {
        let r = image.extent
        guard r.width > 0, r.height > 0 else { return black }
        let s = min(bounds.width/r.width, bounds.height/r.height)
        return image.transformed(by: .init(translationX: -r.minX, y: -r.minY))
            .transformed(by: .init(scaleX: s, y: s))
            .transformed(by: .init(translationX: (bounds.width-r.width*s)/2, y: (bounds.height-r.height*s)/2))
            .composited(over: black).cropped(to: bounds)
    }
    static func pixel(_ image: CIImage) -> CVPixelBuffer? {
        let attrs = [kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any]] as CFDictionary
        var buffer: CVPixelBuffer?
        guard CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, attrs, &buffer) == 0, let buffer else { return nil }
        context.render(image, to: buffer, bounds: bounds, colorSpace: space)
        return buffer
    }
}

struct ReceivedFrames {
    private var frame: CVPixelBuffer?
    private var time: UInt64 = 0
    mutating func update(_ pixel: CVPixelBuffer?, at now: UInt64) {
        frame = pixel
        time = now
    }
    func current(at now: UInt64) -> CVPixelBuffer? {
        guard now >= time, now - time < 1_500_000_000 else { return nil }
        return frame
    }
}
