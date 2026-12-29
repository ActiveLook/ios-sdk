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

#if os(iOS)
import XCTest
@testable import ActiveLookSDK

final class McuMgrFirmwareUpdaterTests: XCTestCase {

    // A zip with a manifest and two MCUboot images, of 136 and 104 bytes
    private let zip = Data(base64Encoded: "UEsDBBQAAAAIAAAAIVyo5DRInAAAAFoBAAANAAAAbWFuaWZlc3QuanNvbrWOywrCMBBFf6XMuoYUHwuXupZudCVSkiaVgeZBE0Qt/XczErErd+7uPVxmzgidG4yIi5seAjoL24KXBUQ0Okcr3hEipNJhr0Nq5xECPolXy03mNBLeM4mWpsap2ZX48J9Bj62I9Cph6cSgiEtqwbWUA2U04qobtErfiXFi2bE57E+7uj4SXzPOKpjK4ivEVzMhq+N/hKrfQpfpBVBLAwQUAAAACAAAACFcSGdp1k4AAACIAAAABwAAAGFwcC5iaW6z3fF5GgMQKACxAwMEsDIwMsABIxMzCysbOwcnFzcPLx8/qXz2TA0GAaDpgeJzc04vOXOw587pu0dPzb0fEvT2yBvb1va+5uqNZi2KwQBQSwMEFAAAAAgAAAAhXAVjdiRMAAAAaAAAAAcAAABuZXQuYmlus93xeRoDEChAMQiwMjAywAEjEzMLKxs7BycXNw8vHz86nz1Tg0EAqLMwXzlGOcmxbY76uckNjpfkTnW8nNBmLNnR9W6b/uMvJ2YBAFBLAQIUAxQAAAAIAAAAIVyo5DRInAAAAFoBAAANAAAAAAAAAAAAAACAAQAAAABtYW5pZmVzdC5qc29uUEsBAhQDFAAAAAgAAAAhXEhnadZOAAAAiAAAAAcAAAAAAAAAAAAAAIABxwAAAGFwcC5iaW5QSwECFAMUAAAACAAAACFcBWN2JEwAAABoAAAABwAAAAAAAAAAAAAAgAE6AQAAbmV0LmJpblBLBQYAAAAAAwADAKUAAACrAQAAAAA=")!

    func test_package_readsImagesFromDownloadedFirmware() throws {
        let package = try McuMgrFirmwareUpdater.package(from: Firmware(with: zip).content)

        XCTAssertEqual(package.images.map { $0.data.count }, [136, 104])
        XCTAssertEqual(package.images.map { $0.image }, [0, 1])
    }

    func test_package_throwsWhenFirmwareIsNotAZip() {
        XCTAssertThrowsError(try McuMgrFirmwareUpdater.package(from: Data([1, 2, 3])))
    }
}
#endif
