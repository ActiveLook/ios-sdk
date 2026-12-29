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

/// The answer of the application to an available update.
///
/// Only the first answer counts, and answers are ignored once cancelled: the application can keep the closures for as
/// long as it wants, for example while it asks the user, and the glasses can be disconnected in the meantime.
internal final class PendingUpdateAnswer {

    private var onAccept: (() -> Void)?
    private var onSkip: (() -> Void)?

    init(onAccept: @escaping () -> Void, onSkip: @escaping () -> Void) {
        self.onAccept = onAccept
        self.onSkip = onSkip
    }

    func accept() {
        onMainThread { self.take(self.onAccept) }
    }

    func skip() {
        onMainThread { self.take(self.onSkip) }
    }

    /// Must be called from the main thread.
    func cancel() {
        onAccept = nil
        onSkip = nil
    }

    private func take(_ closure: (() -> Void)?) {
        cancel()
        closure?()
    }

    private func onMainThread(_ block: @escaping () -> Void) {
        if Thread.isMainThread {
            block()
        } else {
            DispatchQueue.main.async(execute: block)
        }
    }
}
