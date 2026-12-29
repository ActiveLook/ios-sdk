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

/// Data describing an image that can be saved on the device.
public class ImageData {
    
    /// The width of the image
    public let width: UInt16
    
    /// The encoded data representing the image
    public let data: [UInt8]
    
    public let size: UInt32
    
    public init() {
        self.width = 0
        self.data = []
        self.size = 0
    }
    
    public init(width: UInt16, data: [UInt8]) {
        self.width = width
        self.data = data
        self.size = UInt32(data.count)
    }
    
    public init(width: UInt16, data: [UInt8], size: UInt32) {
        self.width = width
        self.data = data
        self.size = size
    }

    /// The first chunk of an `imgSave` command
    internal func saveHeader(id: UInt8, fmt: ImgSaveFmt) -> [UInt8] {
        return [id] + size.asUInt8Array + width.asUInt8Array + [fmt.rawValue]
    }

    /// The size of the chunks following the header
    internal func chunkSize(max: Int, fmt: ImgSaveFmt) -> Int {
        guard fmt == .MONO_1BPP, width > 0 else { return max }
        // In 1bpp, a line can't be truncated between two chunks
        let bytesPerLine = (Int(width) + 7) / 8
        return bytesPerLine > max ? max : max - max % bytesPerLine
    }
}
