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
@testable import ActiveLookSDK

final class PendingUpdateAnswerTests: XCTestCase {

    private var answers: [String] = []

    private func makeAnswer() -> PendingUpdateAnswer {
        return PendingUpdateAnswer(onAccept: { self.answers.append("accept") },
                                   onSkip: { self.answers.append("skip") })
    }

    func test_onlyFirstAnswerCounts() {
        let accepted = makeAnswer()
        accepted.accept()
        accepted.accept()
        accepted.skip()
        XCTAssertEqual(answers, ["accept"])

        let skipped = makeAnswer()
        skipped.skip()
        skipped.accept()
        XCTAssertEqual(answers, ["accept", "skip"])
    }

    func test_answersAreIgnoredOnceCancelled() {
        let answer = makeAnswer()
        answer.cancel()
        answer.accept()
        answer.skip()
        XCTAssertEqual(answers, [])
    }

    func test_answersFromAnotherThread_areHandledOnMainThread() {
        let handled = expectation(description: "handled")
        let answer = PendingUpdateAnswer(onAccept: {
            XCTAssertTrue(Thread.isMainThread)
            handled.fulfill()
        }, onSkip: { XCTFail("not skipped") })

        DispatchQueue.global().async { answer.accept() }
        wait(for: [handled], timeout: 5)
    }

    func test_skip_onlyActsOnAvailableUpdate() {
        let update = SdkGlassesUpdate(for: nil)
        update.skip() // no effect

        let answer = makeAnswer()
        update.skipClosure = { answer.skip() }
        update.skip()
        XCTAssertEqual(answers, ["skip"])
    }
}
