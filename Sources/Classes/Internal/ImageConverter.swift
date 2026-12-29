/*
 
Copyright 2021 Microoled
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
#if canImport(Heatshrink)
import Heatshrink
#endif

/// Encoding of images for the glasses
public class ImageConverter {
    
    internal func getImageData(img: UIImage, fmt: ImgSaveFmt) -> ImageData{
        if fmt == .RG_COLOR_8BPP {
            let (width, pixels) = ImageMDP08.convertRG8bpp(image: img)
            return ImageData(width: UInt16(width),
                             data: ImageConverter.compressHeatshrink(pixels),
                             size: UInt32(pixels.count))
        }

        let matrix : [[Int]] = convert(img: img, fmt: fmt)
        let width : Int = matrix[0].count
        var cmds : [UInt8] = []
        
        switch fmt {
        case .MONO_4BPP:
            cmds = getCmd4Bpp(matrix: matrix)
            return ImageData(width: UInt16(width), data: cmds)
        case .MONO_4BPP_HEATSHRINK, .MONO_4BPP_HEATSHRINK_SAVE_COMP:
            let encodedImg = getCmd4Bpp(matrix: matrix)
            let matrixData = Data(bytes: encodedImg, count: encodedImg.count)
            cmds = getCmdCompress4BppHeatshrink(encodedImg: matrixData)
            return ImageData(width: UInt16(width), data: cmds, size: UInt32(encodedImg.count))
        default:
            print("Unknown image format")
            break
        }
        
        return ImageData()
    }
    
    internal func getImageData1bpp(img: UIImage, fmt: ImgSaveFmt) -> ImageData1bpp{
        let matrix : [[Int]] = convert(img: img, fmt: fmt)
        let width : Int = matrix[0].count
        var cmds : [[UInt8]] = [[]]
        
        switch fmt {
        case .MONO_1BPP:
            cmds = getCmd1Bpp(matrix: matrix)
            break
        default:
            print("Unknown image format")
            break
        }
        
        return ImageData1bpp(width: UInt16(width), data: cmds)
    }
    
    internal func getImageDataStream1bpp(img: UIImage, fmt: ImgStreamFmt) -> ImageData1bpp{
        let matrix : [[Int]] = convertStream(img: img, fmt: fmt)
        let width : Int = matrix[0].count
        var cmds : [[UInt8]] = [[]]
        
        switch fmt {
        case .MONO_1BPP:
            cmds = getCmd1Bpp(matrix: matrix)
            break
        default:
            print("Unknown image format")
            break
        }
        
        return ImageData1bpp(width: UInt16(width), data: cmds)
    }
    
    internal func getImageDataStream4bpp(img: UIImage, fmt: ImgStreamFmt) -> ImageData{
        let matrix : [[Int]] = convertStream(img: img, fmt: fmt)
        let width : Int = matrix[0].count
        var cmds : [UInt8] = []
        
        switch fmt {
        case .MONO_4BPP_HEATSHRINK:
            let encodedImg = getCmd4Bpp(matrix: matrix)
            let matrixData = Data(bytes: encodedImg, count: encodedImg.count)
            cmds = getCmdCompress4BppHeatshrink(encodedImg: matrixData)
            return ImageData(width: UInt16(width), data: cmds, size: UInt32(encodedImg.count))
        default:
            print("Unknown image format")
            break
        }
        
        return ImageData()
    }

    //MARK: - Prepare images

    /// Shrink an image to fit the display (304 x 256), keeping its proportions. Smaller images are not enlarged.
    ///
    /// The orientation of photos is applied: the other methods ignore it, so photos could be displayed sideways.
    /// - Parameter image: The image to save or stream, in any format
    public static func fitToDisplay(_ image: UIImage) -> UIImage {
        let width = image.size.width * image.scale, height = image.size.height * image.scale
        guard width > 0, height > 0 else { return image }

        let ratio = min(304 / width, 256 / height, 1)
        let size = CGSize(width: max(1, (width * ratio).rounded()), height: max(1, (height * ratio).rounded()))

        // The grey formats read the bytes of the image, and expect them in this order
        guard let context = CGContext(data: nil,
                                      width: Int(size.width),
                                      height: Int(size.height),
                                      bitsPerComponent: 8,
                                      bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
        context.interpolationQuality = .high

        // UIKit has its origin at the top left, Core Graphics at the bottom left
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        UIGraphicsPushContext(context)
        image.draw(in: CGRect(origin: .zero, size: size))
        UIGraphicsPopContext()

        return context.makeImage().map { UIImage(cgImage: $0) } ?? image
    }

    //MARK: - Convert pixels to specific format without compression
    private func convert(img: UIImage, fmt: ImgSaveFmt) -> [[Int]]{
        var convert : [[Int]] = [[]]
        
        switch fmt {
        case .MONO_1BPP:
            convert = ImageMDP05().convert1Bpp(image: img)
            break
        case .MONO_4BPP:
            convert = ImageMDP05().convertDefault(image: img)
            break
        case .MONO_4BPP_HEATSHRINK, .MONO_4BPP_HEATSHRINK_SAVE_COMP:
            convert = ImageMDP05().convertDefault(image: img)
            break
        case .RG_COLOR_8BPP:
            // Handled by ImageMDP08
            break
        }
        
        return convert;
    }
    
    private func convertStream(img: UIImage, fmt: ImgStreamFmt) -> [[Int]]{
        var convert : [[Int]] = [[]]
        
        switch fmt {
        case .MONO_1BPP:
            convert = ImageMDP05().convert1Bpp(image: img)
            break
        case .MONO_4BPP_HEATSHRINK:
            convert = ImageMDP05().convertDefault(image: img)
            break
        }
        
        return convert;
    }
    
   
    //MARK: - Prepare command to save image
    private func getCmd4Bpp(matrix : [[Int]]) -> [UInt8]{
        let height = matrix.count
        let width = matrix[0].count
        
        //Compresse img 4 bit per pixel
        var encodedImg : [UInt8] = []
        
        for y in 0 ..< height{
            var b : UInt8 = 0;
            var shift : UInt8 = 0;
            for x in 0 ..< width {
                let pxl : UInt8 = UInt8(matrix[y][x])
                //compress 4 bit per pixel
                b += pxl << shift
                shift += 4
                
                if (shift == 8){
                    encodedImg.append(b)
                    b = 0;
                    shift = 0;
                }
            }
            if (shift != 0){
                encodedImg.append(b)
            }
        }
        return  encodedImg
    }
    
    private func getCmdCompress4BppHeatshrink(encodedImg: Data) -> [UInt8]{
        return ImageConverter.compressHeatshrink([UInt8](encodedImg))
    }

    /// Compress encoded pixels as expected by the glasses, to build an `ImageData` in one of the Heatshrink formats.
    /// - Parameter encodedImg: The encoded pixels. Their count is the `size` to give to `ImageData`.
    public static func compressHeatshrink(_ encodedImg: [UInt8]) -> [UInt8] {
        let encoder = RNHeatshrinkEncoder(windowSize: 8, andLookaheadSize: 4)
        return [UInt8](encoder.encode(Data(encodedImg)))
    }
    
    private func getCmd1Bpp(matrix : [[Int]]) -> [[UInt8]]{
        let height = matrix.count
        let width = matrix[0].count

        //Compress img 1 bit per pixel
        var encodedImg : [[UInt8]] = [[]]
        
        for y in 0 ..< height{
            var byte : UInt8 = 0
            var shift : UInt8 = 0
            var encodedLine : [UInt8] = []
            
            for x in 0 ..< width {
                let pxl : UInt8 = UInt8(matrix[y][x])
                
                //compress 1 bit per pixel
                byte += pxl << shift
                shift += 1
                if(shift == 8){
                    encodedLine.append(byte)
                    byte = 0
                    shift = 0
                }
            }
            if(shift != 0){
                encodedLine.append(byte)
            }
            encodedImg.insert(encodedLine, at: y)
        }
        
        encodedImg.removeLast()
        return encodedImg
    }
}
