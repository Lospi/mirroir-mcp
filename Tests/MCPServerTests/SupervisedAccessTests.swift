/*
 * Copyright 2026 Async-IO.org
 *
 * Licensed under the Apache License, Version 2.0 (the "License"); you may not
 * use this file except in compliance with the License. You may obtain a copy of
 * the License at
 *
 * http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS, WITHOUT
 * WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the
 * License for the specific language governing permissions and limitations under
 * the License.
 */
// ABOUTME: Verify the owner prompt rejects unsupported requests before any UI appears.
// ABOUTME: The real approval dialog is reserved for manual testing.

import XCTest
@testable import mirroir_mcp

final class SupervisedAccessTests: XCTestCase {
    func testBoundary() {
        let review = SupervisedAccess.review
        XCTAssertNil(review("", "tap", [:]))
        XCTAssertNil(review("Maps", "launch_app", ["name": .string("Mail")]))
        XCTAssertNil(review("Maps", "run_steps", [:]))
        XCTAssertNil(review("Maps", "tap", ["target": .string("remote")]))
        XCTAssertNil(review("Maps", "describe_screen", ["scroll": .bool(true)]))
        XCTAssertNotNil(review("Maps", "launch_app", ["name": .string("Maps")]))
        XCTAssertNotNil(review("Maps", "screenshot", [:]))
    }
}
