/*
 
Copyright 2026 Microoled
Licensed under the Apache License, Version 2.0 (the “License”);
you may not use this file except in compliance with the License.
You may obtain a copy of the License at
    http://www.apache.org/licenses/LICENSE-2.0
Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an “AS IS” BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
 
*/

import Foundation
import UIKit

/// Conversion for the red-green display of color glasses (MDP08).
internal enum ImageMDP08 {

    // Color codes are `red | green`, with 9 levels each.
    private static let redCodes: [UInt8] = [0x00, 0x04, 0x20, 0x14, 0x18, 0x28, 0x1C, 0x38, 0x3C]
    private static let greenCodes: [UInt8] = [0x00, 0x01, 0x02, 0x41, 0x81, 0x82, 0x43, 0x83, 0xC3]

    // sRGB values sampled from the palette picture of the ActiveLook API documentation (5.5.5), one row per red code
    // and one column per green code. ActiveLook does not specify a conversion from RGB: this is an approximation.
    private static let paletteRGB: [[UInt32]] = [
        [0x000000, 0x4A6100, 0x5A7601, 0x688600, 0x739502, 0x7CA300, 0x7FA900, 0x88B400, 0x93C400],
        [0xB43600, 0xA27501, 0xAA8601, 0xB19300, 0xB8A000, 0xBEAC00, 0xC0B200, 0xC7BC02, 0xD0CA00],
        [0xD74302, 0xBD7E01, 0xC38D00, 0xC99A00, 0xCFA600, 0xD5B201, 0xD7B703, 0xDDC102, 0xE3CF00],
        [0xF34C00, 0xD28601, 0xD89400, 0xDDA000, 0xE2AC00, 0xE6B701, 0xE9BC00, 0xEFC503, 0xF5D302],
        [0xFF5502, 0xE68E00, 0xEA9C00, 0xEFA700, 0xF4B201, 0xF8BC02, 0xFAC100, 0xFFCB00, 0xFFD301],
        [0xFF5D01, 0xF69502, 0xFCA200, 0xFFAC00, 0xFFB400, 0xFFBA01, 0xFFBE00, 0xFFC300, 0xFFCB00],
        [0xFF6000, 0xFF9800, 0xFFA202, 0xFFAA01, 0xFFB100, 0xFFB800, 0xFFBB00, 0xFFC002, 0xFFC803],
        [0xFF6702, 0xFF9602, 0xFF9F01, 0xFFA602, 0xFFAD00, 0xFFB301, 0xFFB602, 0xFFBB00, 0xFFC300],
        [0xFF7000, 0xFF9300, 0xFF9B00, 0xFFA100, 0xFEA800, 0xFFAD00, 0xFFB000, 0xFFB502, 0xFFBC00]
    ]

    private static let palette: [(code: UInt8, r: Int, g: Int, b: Int)] = redCodes.indices.flatMap { row in
        greenCodes.indices.map { column in
            let rgb = Int(paletteRGB[row][column])
            return (redCodes[row] | greenCodes[column], rgb >> 16, rgb >> 8 & 0xFF, rgb & 0xFF)
        }
    }

    /// The code of the closest color that the display can show
    static func colorCode(r: UInt8, g: UInt8, b: UInt8) -> UInt8 {
        func distance(_ color: (code: UInt8, r: Int, g: Int, b: Int)) -> Int {
            let dr = color.r - Int(r), dg = color.g - Int(g), db = color.b - Int(b)
            return dr * dr + dg * dg + db * db
        }
        return palette.min { distance($0) < distance($1) }!.code
    }

    /// Convert to 1 byte per pixel, rotated by 180° like the other formats. Transparent pixels are drawn over black.
    static func convertRG8bpp(image: UIImage) -> (width: Int, pixels: [UInt8]) {
        guard let cgImage = image.cgImage else {
            fatalError("Couldn't access image data")
        }

        // Draw into a known layout: the bytes of a CGImage can be in any order (RGBA, BGRA...)
        let width = cgImage.width, height = cgImage.height
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        rgba.withUnsafeMutableBytes { buffer in
            let context = CGContext(data: buffer.baseAddress,
                                    width: width,
                                    height: height,
                                    bitsPerComponent: 8,
                                    bytesPerRow: width * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            context?.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        }

        var knownCodes: [UInt32: UInt8] = [:]
        var pixels: [UInt8] = []
        pixels.reserveCapacity(width * height)

        for offset in stride(from: (width * height - 1) * 4, through: 0, by: -4) {
            let r = rgba[offset], g = rgba[offset + 1], b = rgba[offset + 2]
            let rgb = UInt32(r) << 16 | UInt32(g) << 8 | UInt32(b)
            let code = knownCodes[rgb] ?? colorCode(r: r, g: g, b: b)
            knownCodes[rgb] = code
            pixels.append(code)
        }
        return (width, pixels)
    }
}
