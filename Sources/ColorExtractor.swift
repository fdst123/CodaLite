import SwiftUI
import UIKit

enum ColorExtractor {
    static func extractDominantColor(from image: UIImage?) -> Color {
        guard let image,
              let cgImage = image.cgImage else {
            return Color(red: 0.24, green: 0.20, blue: 0.42)
        }

        let width = 16
        let height = 16
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        var rawData = [UInt8](repeating: 0, count: height * bytesPerRow)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &rawData,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return Color(red: 0.24, green: 0.20, blue: 0.42)
        }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var totalR: Double = 0
        var totalG: Double = 0
        var totalB: Double = 0
        var count: Double = 0

        for y in 0..<height {
            for x in 0..<width {
                let offset = y * bytesPerRow + x * bytesPerPixel
                let r = Double(rawData[offset]) / 255.0
                let g = Double(rawData[offset + 1]) / 255.0
                let b = Double(rawData[offset + 2]) / 255.0
                let a = Double(rawData[offset + 3]) / 255.0

                guard a > 0.2 else { continue }
                let luminance = 0.299 * r + 0.587 * g + 0.114 * b
                if luminance < 0.08 || luminance > 0.94 { continue }

                totalR += r
                totalG += g
                totalB += b
                count += 1
            }
        }

        guard count > 0 else {
            return Color(red: 0.24, green: 0.20, blue: 0.42)
        }

        let uiColor = UIColor(
            red: CGFloat(totalR / count),
            green: CGFloat(totalG / count),
            blue: CGFloat(totalB / count),
            alpha: 1.0
        )

        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        uiColor.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)

        let tunedColor = UIColor(
            hue: hue,
            saturation: min(max(saturation * 1.15, 0.28), 0.85),
            brightness: min(max(brightness * 0.72, 0.22), 0.65),
            alpha: 1.0
        )
        return Color(tunedColor)
    }
}
