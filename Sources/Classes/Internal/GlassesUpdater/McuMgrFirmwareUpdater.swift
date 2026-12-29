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
import Foundation
import iOSMcuManagerLibrary

/// Updates the firmware of `ALK03` glasses (Engo 3), which use Nordic's MCUmgr instead of SUOTA.
///
/// Unlike `FirmwareUpdater`, this must not become the delegate of the glasses' peripheral: Nordic's transport uses
/// its own `CBCentralManager` and `CBPeripheral`, and `Glasses` still has to handle its own write callbacks.
internal final class McuMgrFirmwareUpdater {

    // MARK: - Private properties

    // Same settings as the Android SDK. `testAndConfirm` lets the bootloader revert to the previous firmware if the
    // new one does not boot.
    private static let configuration = FirmwareUpgradeConfiguration(
        estimatedSwapTime: 10,
        eraseAppSettings: false,
        pipelineDepth: 3,
        byteAlignment: .fourByte,
        upgradeMode: .testAndConfirm)

    private weak var sdk: ActiveLookSDK?

    private let glasses: Glasses
    private let successClosure: () -> Void
    private let errorClosure: (GlassesUpdateError) -> Void

    private var transport: McuMgrBleTransport?
    private var upgradeManager: FirmwareUpgradeManager?
    private var uploadProgress = UploadProgress(imageSizes: [])


    // MARK: - Life cycle

    init(glasses: Glasses,
         sdk: ActiveLookSDK?,
         onSuccess successClosure: @escaping () -> Void,
         onError errorClosure: @escaping (GlassesUpdateError) -> Void)
    {
        self.glasses = glasses
        self.sdk = sdk
        self.successClosure = successClosure
        self.errorClosure = errorClosure
    }


    // MARK: - Internal methods

    func update(with firmware: Firmware)
    {
        let package: McuMgrPackage
        do {
            package = try Self.package(from: firmware.content)
        } catch {
            errorClosure(.firmwareUpdater(message: "invalid firmware package: \(error.localizedDescription)"))
            return
        }

        glasses.clear()
        glasses.layoutDisplay(id: 0x09, text: "")

        uploadProgress = UploadProgress(imageSizes: package.images.map { $0.data.count })

        let transport = McuMgrBleTransport(glasses.peripheral)
        let upgradeManager = FirmwareUpgradeManager(transport: transport, delegate: self)
        self.transport = transport
        self.upgradeManager = upgradeManager

        // Nordic requires the main thread, but the application can authorize the update from any thread
        DispatchQueue.main.async {
            guard !self.isFinished else { return }
            upgradeManager.start(package: package, using: Self.configuration)
        }
    }

    /// Stops the update without calling any closure.
    func abort()
    {
        // Nordic's manager retains itself while an upgrade is in progress, so releasing it is not enough.
        let upgradeManager = self.upgradeManager
        finish()
        upgradeManager?.cancel()
    }

    /// `McuMgrPackage` can only be read from a file, whose extension must be `zip`.
    static func package(from content: Data) throws -> McuMgrPackage
    {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("zip")
        defer { try? FileManager.default.removeItem(at: url) }

        try content.write(to: url)
        return try McuMgrPackage(from: url)
    }


    // MARK: - Private methods

    private var isFinished: Bool { upgradeManager == nil }

    private func finish()
    {
        upgradeManager = nil
        transport?.close()
        transport = nil
    }

    private func failed(_ message: String)
    {
        guard !isFinished else { return }
        finish()
        errorClosure(.firmwareUpdater(message: message))
    }
}


// MARK: - FirmwareUpgradeDelegate

extension McuMgrFirmwareUpdater: FirmwareUpgradeDelegate {

    func upgradeDidStart(controller: FirmwareUpgradeController) {}

    func upgradeStateDidChange(from previousState: FirmwareUpgradeState, to newState: FirmwareUpgradeState)
    {
        guard !isFinished, newState == .reset else { return }

        // The glasses are about to disconnect. Nordic's transport reconnects to confirm the new firmware,
        // so the SDK must not reconnect before `upgradeDidComplete()`.
        glasses.isIntentionalDisconnect = true
        sdk?.updateParameters.notify(.rebooting)
    }

    func upgradeDidComplete()
    {
        guard !isFinished else { return }
        finish()
        successClosure()
    }

    func upgradeDidFail(inState state: FirmwareUpgradeState, with error: Error)
    {
        failed("upgrade failed while \(state): \(error.localizedDescription)")
    }

    func upgradeDidCancel(state: FirmwareUpgradeState)
    {
        failed("upgrade cancelled while \(state)")
    }

    func uploadProgressDidChange(bytesSent: Int, imageSize: Int, timestamp: Date)
    {
        guard !isFinished else { return }
        sdk?.updateParameters.notify(.updatingFw, uploadProgress.update(bytesSent: bytesSent, imageSize: imageSize))
    }
}
#endif
