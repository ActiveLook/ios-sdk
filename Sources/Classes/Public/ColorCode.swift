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

/// Red-green color codes for `Glasses.color(level:)` and `Glasses.txt(...)`.
///
/// Only for color glasses, see `Glasses.isColorCapable()`: other glasses expect a grey level between 0 and 15.
public enum ColorCode {
    public static let black: UInt8 = 0x00
    public static let dimRed: UInt8 = 0x04
    public static let red: UInt8 = 0x3C
    public static let dimGreen: UInt8 = 0x01
    public static let green: UInt8 = 0xC3
    public static let orange: UInt8 = 0x7D
    public static let yellow: UInt8 = 0xFF

    /// The color code that is the closest to a mix of red and green. The display has 9 levels of each, and no blue.
    /// - Parameters:
    ///   - red: The red level, between 0 and 255
    ///   - green: The green level, between 0 and 255
    public static func from(red: UInt8, green: UInt8) -> UInt8 {
        return ImageMDP08.colorCode(r: red, g: green)
    }
}
