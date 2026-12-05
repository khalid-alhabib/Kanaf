import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Kanaf's mark, traced from the design (coordinates in the design's own space, y down).
func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a)
}

func draw(size: Int, background: CGColor?, stroke: CGColor, head1: CGColor, head2: CGColor, markWidth: CGFloat, out: String) {
    let s = CGFloat(size)
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    if let background { ctx.setFillColor(background); ctx.fill(CGRect(x: 0, y: 0, width: s, height: s)) }
    // Design space: the mark spans x 145...650, y 217...425. Fit it to markWidth of the icon, centred.
    let scale = s * markWidth / 505
    let cx: CGFloat = 397.5, cy: CGFloat = 321
    ctx.translateBy(x: s / 2, y: s / 2)
    ctx.scaleBy(x: scale, y: -scale)            // y down, like the design
    ctx.translateBy(x: -cx, y: -cy)

    // The stroke: hook on the left, the long line, up the right side, and the arm curling back.
    let line = CGMutablePath()
    line.move(to: CGPoint(x: 161, y: 364))
    line.addLine(to: CGPoint(x: 161, y: 368))
    line.addCurve(to: CGPoint(x: 202, y: 409), control1: CGPoint(x: 161, y: 392), control2: CGPoint(x: 178, y: 409))
    line.addLine(to: CGPoint(x: 634, y: 409))
    line.addLine(to: CGPoint(x: 634, y: 274))
    line.addCurve(to: CGPoint(x: 526, y: 234), control1: CGPoint(x: 600, y: 248), control2: CGPoint(x: 566, y: 237))
    ctx.addPath(line)
    ctx.setStrokeColor(stroke)
    ctx.setLineWidth(32)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.strokePath()

    // Two people: a head and a half-round body sitting on the line.
    func person(head: CGPoint, r: CGFloat, body: CGPoint, br: CGFloat, color: CGColor) {
        ctx.setFillColor(color)
        ctx.fillEllipse(in: CGRect(x: head.x - r, y: head.y - r, width: 2 * r, height: 2 * r))
        let b = CGMutablePath()
        b.move(to: CGPoint(x: body.x - br, y: body.y))
        b.addArc(center: body, radius: br, startAngle: .pi, endAngle: 0, clockwise: false)
        b.closeSubpath()
        ctx.addPath(b); ctx.fillPath()
    }
    person(head: CGPoint(x: 368, y: 288), r: 30, body: CGPoint(x: 366, y: 400), br: 60, color: head1)
    person(head: CGPoint(x: 493, y: 304), r: 27.5, body: CGPoint(x: 493, y: 400), br: 43, color: head2)

    let image = ctx.makeImage()!
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
}

let dir = CommandLine.arguments[1]
let green = rgb(0x2F7A57), mint = rgb(0x7DBE96), pale = rgb(0xCDE8D4), white = rgb(0xFFFFFF)
// Light: the design's app icon.
draw(size: 1024, background: green, stroke: white, head1: white, head2: pale, markWidth: 0.755, out: "\(dir)/icon-1024.png")
// Dark: the green mark on a clear background, the second person in mint. iOS draws its own dark
// background behind it, the same one as Messages and Calculator, so it sits with them on the home screen.
draw(size: 1024, background: nil, stroke: green, head1: green, head2: mint, markWidth: 0.755, out: "\(dir)/icon-dark-1024.png")
// Tinted: iOS colours it itself from a grey picture; the second person a little lighter.
draw(size: 1024, background: nil, stroke: white, head1: white, head2: rgb(0xFFFFFF, 0.6), markWidth: 0.755, out: "\(dir)/icon-tinted-1024.png")
// The big logo on the design's pale ground, to compare with the original.
draw(size: 1024, background: rgb(0xF3F8F2), stroke: green, head1: green, head2: mint, markWidth: 0.8, out: "\(dir)/logo-preview.png")
// The mark alone on a clear background, for inside the app (the mission screen): light and dark.
draw(size: 1024, background: nil, stroke: green, head1: green, head2: mint, markWidth: 0.96, out: "\(dir)/mark-light.png")
draw(size: 1024, background: nil, stroke: mint, head1: mint, head2: pale, markWidth: 0.96, out: "\(dir)/mark-dark.png")
