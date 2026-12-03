import Foundation
import CoreImage

let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: directory) }
let file = directory.appendingPathComponent("frame")
func rgb(_ image: CIImage, at x: CGFloat, _ y: CGFloat) -> [UInt8] {
    var pixel = [UInt8](repeating: 0, count: 4)
    Feed.context.render(image, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: x, y: y, width: 1, height: 1), format: .RGBA8, colorSpace: Feed.space)
    return Array(pixel.prefix(3))
}
func black(_ image: CIImage) -> Bool { rgb(image, at: 640, 360).allSatisfy { $0 < 4 } }
let source = CIImage(color: CIColor(red: 1, green: 0, blue: 0)).cropped(to: CGRect(x: 10, y: 20, width: 100, height: 200))
let frame = Feed.fit(source)
precondition(frame.extent == Feed.bounds)
precondition(rgb(frame, at: 1, 360) == [0, 0, 0])
precondition(black(Feed.read(from: file)))
let jpeg = Feed.context.jpegRepresentation(of: frame, colorSpace: Feed.space, options: [:])!
try Feed.publish(jpeg, to: file)
precondition(rgb(Feed.read(from: file), at: 640, 360)[0] > 245)
try Feed.publish(Data(), to: file)
precondition(black(Feed.read(from: file)))
var expired = Data(repeating: 0, count: 8)
expired.append(jpeg)
try expired.write(to: file)
precondition(black(Feed.read(from: file)))
print("Passed frame size, letterboxing, stopped output, live output, paused output and expired feed checks.")
