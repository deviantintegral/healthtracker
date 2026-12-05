import CoreGraphics

/// A drawn stand-in for a photo of a dish: a bowl of tomato lentil soup on
/// a table. Used in stub mode (the stub camera's recipe photo) and by the UI
/// test seed. Drawn in code, so screenshots need no photo with a licence.
enum SampleDishPhoto {
    static func make(width: Int = 640, height: Int = 480) -> CGImage? {
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        let w = CGFloat(width)
        let h = CGFloat(height)
        func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> CGColor {
            CGColor(red: red, green: green, blue: blue, alpha: 1)
        }

        // A wooden table: warm boards.
        for board in 0..<6 {
            let shade = board.isMultiple(of: 2) ? 0.0 : 0.04
            context.setFillColor(color(0.62 - shade, 0.42 - shade, 0.26 - shade))
            context.fill(CGRect(x: 0, y: CGFloat(board) * h / 6, width: w, height: h / 6))
        }

        let center = CGPoint(x: w / 2, y: h / 2)
        func circle(_ radius: CGFloat, _ fill: CGColor, offset: CGPoint = .zero) {
            context.setFillColor(fill)
            context.fillEllipse(in: CGRect(
                x: center.x + offset.x - radius, y: center.y + offset.y - radius,
                width: radius * 2, height: radius * 2
            ))
        }

        // Plate, bowl and soup.
        circle(h * 0.46, color(0.30, 0.20, 0.12), offset: CGPoint(x: 8, y: -10))
        circle(h * 0.46, color(0.95, 0.95, 0.93))
        circle(h * 0.36, color(0.84, 0.84, 0.82))
        circle(h * 0.33, color(0.80, 0.30, 0.16))
        circle(h * 0.24, color(0.86, 0.38, 0.18), offset: CGPoint(x: -10, y: 8))

        // Lentils and herbs, at fixed places so the photo never changes.
        let lentils: [(CGFloat, CGFloat)] = [
            (-0.18, 0.05), (-0.10, -0.12), (0.02, 0.16), (0.12, -0.04), (0.20, 0.10),
            (-0.04, -0.20), (0.16, -0.18), (-0.22, -0.08), (0.06, 0.02), (-0.12, 0.18),
        ]
        for (x, y) in lentils {
            circle(h * 0.018, color(0.55, 0.36, 0.14), offset: CGPoint(x: x * h, y: y * h))
        }
        let herbs: [(CGFloat, CGFloat)] = [(-0.06, 0.08), (0.10, 0.14), (0.00, -0.08), (-0.16, -0.16), (0.18, -0.02)]
        for (x, y) in herbs {
            circle(h * 0.022, color(0.24, 0.55, 0.22), offset: CGPoint(x: x * h, y: y * h))
        }

        // A spoon resting on the plate.
        context.setFillColor(color(0.70, 0.71, 0.74))
        context.fillEllipse(in: CGRect(x: center.x + h * 0.34, y: center.y - h * 0.05, width: h * 0.10, height: h * 0.07))
        context.fill(CGRect(x: center.x + h * 0.43, y: center.y - h * 0.025, width: h * 0.30, height: h * 0.022))

        return context.makeImage()
    }
}
