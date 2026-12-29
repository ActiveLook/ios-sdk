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

    /// The color code of a pixel. Blue is ignored, since the display cannot show it.
    ///
    /// This is the conversion used by ActiveLook in `ColorImageConverter.java`, in the Android demo app.
    static func colorCode(r: UInt8, g: UInt8) -> UInt8 {
        func level(_ value: UInt8) -> Int {
            return Int((Double(value) * 8 / 255).rounded())
        }
        return redCodes[level(r)] | greenCodes[level(g)]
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

        let pixels = stride(from: (width * height - 1) * 4, through: 0, by: -4).map { offset in
            colorCode(r: rgba[offset], g: rgba[offset + 1])
        }
        return (width, pixels)
    }
}
