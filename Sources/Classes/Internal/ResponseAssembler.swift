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

/// A complete message received from the glasses.
internal struct ResponseFrame: Equatable {
    let commandId: UInt8
    let queryId: [UInt8]
    let data: [UInt8]
}

/// Rebuilds the messages sent by the glasses. A notification can hold a part of a message, or several messages.
internal struct ResponseAssembler {

    private static let header: UInt8 = 0xFF
    private static let footer: UInt8 = 0xAA
    // Header + CommandID + CommandFormat + Length on 2 bytes + QueryID + Data + Footer
    private static let maxLength = 5 + 15 + 512 + 1

    private var buffer: [UInt8] = []

    mutating func append(_ bytes: [UInt8]) -> [ResponseFrame]
    {
        buffer.append(contentsOf: bytes)

        var frames: [ResponseFrame] = []
        while true {
            // Skip anything that cannot be the start of a message
            buffer.removeFirst(buffer.firstIndex(of: Self.header) ?? buffer.count)
            guard buffer.count >= 5 else { return frames }

            let hasLongLength = buffer[2] & 0x10 != 0
            let queryIdLength = Int(buffer[2] & 0x0F)
            let length = hasLongLength ? Int(buffer[3]) << 8 | Int(buffer[4]) : Int(buffer[3])
            let queryIdStart = hasLongLength ? 5 : 4
            let dataStart = queryIdStart + queryIdLength

            guard length > dataStart, length <= Self.maxLength else {
                buffer.removeFirst()
                continue
            }

            guard buffer.count >= length else { return frames }

            guard buffer[length - 1] == Self.footer else {
                buffer.removeFirst()
                continue
            }

            frames.append(ResponseFrame(commandId: buffer[1],
                                        queryId: Array(buffer[queryIdStart..<dataStart]),
                                        data: Array(buffer[dataStart..<(length - 1)])))
            buffer.removeFirst(length)
        }
    }
}
