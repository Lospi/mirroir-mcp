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
// ABOUTME: Check the supervised target, local OCR, and owner prompt policy.
// ABOUTME: Tests do not open the macOS approval dialog.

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
        XCTAssertTrue(review("Maps", "swipe", [:])?.contains("background window") == true)
    }

    func testSupervisedRegistryPinsAppleMirroringAndLocalOCR() throws {
        let registry = TargetAssembly.registry(launchPolicy: nil, supervised: true) {
            XCTFail("A supervised session must ignore the configured targets")
            return nil
        }
        XCTAssertEqual(registry.allTargetNames, ["iphone"])
        let target = try XCTUnwrap(registry.resolve())
        let bridge = try XCTUnwrap(target.bridge as? MirroringBridge)
        XCTAssertEqual(bridge.bundleIdentifier, IPhoneMirroringTarget.realMirroringBundleID)
        let describer = try XCTUnwrap(target.describer as? ScreenDescriber)
        let ocr = try XCTUnwrap(target.ocrDescriber as? ScreenDescriber)
        XCTAssertTrue(describer === ocr)
    }

    func testApprovalPromptIdentifiesTheMirroringWindow() throws {
        let prompt = try XCTUnwrap(SupervisedAccess.review(app: "Maps", tool: "screenshot", arguments: [:]))
        XCTAssertTrue(prompt.contains("iPhone Mirroring window"))
        XCTAssertTrue(prompt.contains("Maps"))
    }
}
