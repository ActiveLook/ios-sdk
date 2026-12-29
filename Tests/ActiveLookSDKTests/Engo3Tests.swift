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

import XCTest
import UIKit
import Heatshrink
@testable import ActiveLookSDK

final class Engo3Tests: XCTestCase {

    // MARK: - Hardware and versions

    private func deviceInformation(hardware: String?) -> DeviceInformation {
        return DeviceInformation(nil, nil, nil, hardware, nil, nil)
    }

    func test_hardwareVersion_selectsDisplayAndUpdater() {
        let engo3 = deviceInformation(hardware: "ALK03-MDP08ACRG")
        XCTAssertTrue(engo3.hasColorDisplay)
        XCTAssertTrue(engo3.usesMcuMgr)

        for hardware in ["ALK02-MDP05", nil] {
            XCTAssertFalse(deviceInformation(hardware: hardware).hasColorDisplay)
            XCTAssertFalse(deviceInformation(hardware: hardware).usesMcuMgr)
        }
    }

    func test_firmwareVersion_parsesEveryFormat() {
        func numbers(_ version: String) -> [Int] {
            let parsed = FirmwareVersion.parse(version)
            return [parsed.major, parsed.minor, parsed.patch].map { Int($0) }
        }
        XCTAssertEqual(numbers("v4.11.2b"), [4, 11, 2])
        XCTAssertEqual(numbers("5.0.1-rc12"), [5, 0, 1])
        XCTAssertEqual(numbers("4.12"), [4, 12, 0])
        XCTAssertEqual(numbers(""), [0, 0, 0])
        XCTAssertEqual(FirmwareVersion.parse("4.9.0").compare(to: .parse("v4.12.0b")), .orderedAscending)
        XCTAssertEqual(FirmwareVersion.parse("4.12").compare(to: .parse("v4.12.0b")), .orderedSame)
        XCTAssertEqual(FirmwareVersion.parse("5.0").compare(to: .parse("v4.12.0b")), .orderedDescending)
    }

    // MARK: - Upload progress

    func test_uploadProgress_coversEveryImage() {
        var progress = UploadProgress(imageSizes: [300, 100])
        XCTAssertEqual(progress.update(bytesSent: 150, imageSize: 300), 37.5)
        XCTAssertEqual(progress.update(bytesSent: 300, imageSize: 300), 75)
        XCTAssertEqual(progress.update(bytesSent: 50, imageSize: 100), 87.5)
        XCTAssertEqual(progress.update(bytesSent: 100, imageSize: 100), 100)
    }

    func test_uploadProgress_handlesImagesOfTheSameSize() {
        var progress = UploadProgress(imageSizes: [100, 100])
        XCTAssertEqual(progress.update(bytesSent: 100, imageSize: 100), 50)
        XCTAssertEqual(progress.update(bytesSent: 0, imageSize: 100), 50)
        XCTAssertEqual(progress.update(bytesSent: 50, imageSize: 100), 75)
    }

    // MARK: - Responses

    private let battery: [UInt8] = [0xFF, 0x05, 0x01, 0x07, 0x2A, 0x64, 0xAA]
    private let batteryFrame = ResponseFrame(commandId: 0x05, queryId: [0x2A], data: [0x64])

    func test_assembler_readsTwoMessagesInOneNotification() {
        var assembler = ResponseAssembler()
        XCTAssertEqual(assembler.append(battery + battery), [batteryFrame, batteryFrame])
    }

    func test_assembler_readsMessageSplitAtAnyByte() {
        for index in 1..<battery.count {
            var assembler = ResponseAssembler()
            XCTAssertEqual(assembler.append(Array(battery[..<index])), [])
            XCTAssertEqual(assembler.append(battery[index...] + battery), [batteryFrame, batteryFrame])
        }
    }

    func test_assembler_readsLongMessages() {
        // The content can include the header and footer bytes
        let content = [UInt8](repeating: 0xFF, count: 150) + [UInt8](repeating: 0xAA, count: 150)
        let message: [UInt8] = [0xFF, 0xD3, 0x11, 0x01, 0x33, 0x01] + content + [0xAA]
        XCTAssertEqual(message.count, 0x0133)

        var assembler = ResponseAssembler()
        let frames = message.chunked(into: 20).flatMap { assembler.append($0) }
        XCTAssertEqual(frames, [ResponseFrame(commandId: 0xD3, queryId: [0x01], data: content)])
    }

    func test_assembler_recoversFromInvalidData() {
        var assembler = ResponseAssembler()
        XCTAssertEqual(assembler.append([0x00, 0xAA, 0xFF, 0x05, 0x01, 0x02, 0x00] + battery), [batteryFrame])
    }

    // MARK: - Color images

    func test_imgSaveHeader_matchesDocumentation() {
        // ActiveLook API documentation, 5.5.5: 0xFF41000D0A00000096000F0AAA
        let image = ImageData(width: 15, data: [], size: 150)
        XCTAssertEqual(image.saveHeader(id: 10, fmt: .RG_COLOR_8BPP), [0x0A, 0, 0, 0, 0x96, 0, 0x0F, 0x0A])
    }

    func test_heatshrink_matchesDocumentation() {
        // ActiveLook API documentation, 5.5.5: a 15 x 10 image
        let documented: [UInt8] = [
            0x00, 0x2E, 0x6C, 0x00, 0x20, 0xCB, 0x02, 0x38, 0x35, 0x00, 0xF8, 0x26, 0x91, 0x22, 0x10, 0xAC,
            0x1B, 0x84, 0x0A, 0x07, 0x68, 0x1A, 0x0C, 0x8C, 0x0F, 0x40, 0x5A, 0x82, 0x94, 0x0E, 0x80
        ]
        let decoder = RNHeatshrinkDecoder(windowSize: 8, andLookaheadSize: 4)
        let pixels = [UInt8](decoder.decode(Data(documented)))

        XCTAssertEqual(pixels.count, 150)
        XCTAssertEqual(ImageConverter.compressHeatshrink(pixels), documented)
    }

    func test_colorCode_matchesAndroidDemo() {
        XCTAssertEqual(ImageMDP08.colorCode(r: 0, g: 0), 0x00)
        XCTAssertEqual(ImageMDP08.colorCode(r: 255, g: 0), 0x3C)
        XCTAssertEqual(ImageMDP08.colorCode(r: 0, g: 255), 0xC3)
        XCTAssertEqual(ImageMDP08.colorCode(r: 255, g: 255), 0xFF)
        // 128 is level 4 of 8, and levels change halfway: 15 is level 0, 16 is level 1
        XCTAssertEqual(ImageMDP08.colorCode(r: 128, g: 128), 0x18 | 0x81)
        XCTAssertEqual(ImageMDP08.colorCode(r: 15, g: 16), 0x01)
    }

    func test_colorCode_constantsMatchLevels() {
        XCTAssertEqual(ColorCode.from(red: 0, green: 0), ColorCode.black)
        XCTAssertEqual(ColorCode.from(red: 32, green: 0), ColorCode.dimRed)
        XCTAssertEqual(ColorCode.from(red: 255, green: 0), ColorCode.red)
        XCTAssertEqual(ColorCode.from(red: 0, green: 32), ColorCode.dimGreen)
        XCTAssertEqual(ColorCode.from(red: 0, green: 255), ColorCode.green)
        XCTAssertEqual(ColorCode.from(red: 255, green: 96), ColorCode.orange)
        XCTAssertEqual(ColorCode.from(red: 255, green: 255), ColorCode.yellow)
    }

    // MARK: - Fit to display

    /// The left half is red, and the right half is green
    private func redGreenImage(width: Int, height: Int, scale: CGFloat = 1,
                               orientation: UIImage.Orientation = .up) throws -> UIImage {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))
        context.setFillColor(red: 0, green: 1, blue: 0, alpha: 1)
        context.fill(CGRect(x: width / 2, y: 0, width: width - width / 2, height: height))
        return UIImage(cgImage: try XCTUnwrap(context.makeImage()), scale: scale, orientation: orientation)
    }

    func test_fitToDisplay_shrinksWithoutEnlarging() throws {
        let cases: [(width: Int, height: Int, scale: CGFloat, fitted: [Int])] = [
            (4000, 3000, 1, [304, 228]), // limited by the width
            (1000, 2000, 1, [128, 256]), // limited by the height
            (608, 512, 2, [304, 256]),   // the scale of the screen does not matter
            (100, 50, 1, [100, 50]),
            (100, 50, 2, [100, 50]),
            (5000, 1, 1, [304, 1])
        ]
        for (width, height, scale, fitted) in cases {
            let image = ImageConverter.fitToDisplay(try redGreenImage(width: width, height: height, scale: scale))
            let cgImage = try XCTUnwrap(image.cgImage)
            XCTAssertEqual([cgImage.width, cgImage.height], fitted, "\(width) x \(height)")
        }
    }

    func test_fitToDisplay_appliesOrientation() throws {
        // Position of red once the photo is upright
        let cases: [(orientation: UIImage.Orientation, redRows: Range<Int>, redColumns: Range<Int>)] = [
            (.up, 0..<100, 0..<100),
            (.down, 0..<100, 100..<200),
            (.right, 0..<100, 0..<100), // red at the top
            (.left, 100..<200, 0..<100) // red at the bottom
        ]
        for (orientation, redRows, redColumns) in cases {
            let image = ImageConverter.fitToDisplay(try redGreenImage(width: 200, height: 100, orientation: orientation))
            let pixels = image.getPixels() // reads the bytes like the grey formats
            let isUpright = orientation == .up || orientation == .down
            XCTAssertEqual([pixels[0].count, pixels.count], isUpright ? [200, 100] : [100, 200])

            for (y, row) in pixels.enumerated() {
                for (x, pixel) in row.enumerated() {
                    let isRed = redRows.contains(y) && redColumns.contains(x)
                    guard pixel.r == (isRed ? 255 : 0), pixel.g == (isRed ? 0 : 255), pixel.b == 0 else {
                        return XCTFail("orientation \(orientation.rawValue): wrong color at \(x), \(y)")
                    }
                }
            }
        }
    }

    func test_convertRG8bpp_rotatesAndIgnoresByteOrder() throws {
        // 2 x 2: red, green / blue, transparent
        let rgba: [[UInt8]] = [[255, 0, 0, 255], [0, 255, 0, 255], [0, 0, 255, 255], [0, 0, 0, 0]]
        let bgra = rgba.map { [$0[2], $0[1], $0[0], $0[3]] }

        let rgbaInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        let bgraInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue)
            .union(.byteOrder32Little)

        for (bytes, info) in [(rgba, rgbaInfo), (bgra, bgraInfo)] {
            let provider = try XCTUnwrap(CGDataProvider(data: Data(bytes.flatMap { $0 }) as CFData))
            let cgImage = try XCTUnwrap(CGImage(
                width: 2, height: 2, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: 8,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info, provider: provider,
                decode: nil, shouldInterpolate: false, intent: .defaultIntent))

            let converted = ImageMDP08.convertRG8bpp(image: UIImage(cgImage: cgImage))
            XCTAssertEqual(converted.width, 2)
            XCTAssertEqual(converted.pixels, [0x00, 0x00, 0xC3, 0x3C])
        }
    }
}
