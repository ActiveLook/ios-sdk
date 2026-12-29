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
