import Foundation
import CoreImage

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
var received = ReceivedFrames()
precondition(received.current(at: 42) == nil)
let red = Feed.pixel(frame)!
received.update(red, at: 100)
precondition(rgb(CIImage(cvPixelBuffer: received.current(at: 101)!), at: 640, 360)[0] > 245)
precondition(received.current(at: 1_500_000_100) == nil)
received.update(Feed.pixel(Feed.black), at: 200)
precondition(black(CIImage(cvPixelBuffer: received.current(at: 201)!)))
received.update(nil, at: 300)
precondition(received.current(at: 301) == nil)
print("Passed frame size, letterboxing, live output, expired feed, pause and stop checks.")
