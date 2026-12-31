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
// ABOUTME: One owner-selected iPhone app and one local decision per MCP call.
// ABOUTME: Only the human can verify the foreground iOS app through Mirroring.

import Foundation
import HelperLib

enum SupervisedAccess {
    static let app = ProcessInfo.processInfo.environment["MIRROIR_SUPERVISED_APP"]
    static let primitives: Set<String> = [
        "screenshot", "describe_screen", "tap", "swipe", "type_text", "launch_app",
    ]

    static func visible(_ tool: String) -> Bool {
        app == nil || primitives.contains(tool)
    }

    static func review(app: String, tool: String, arguments: [String: JSONValue]) -> String? {
        guard primitives.contains(tool), !app.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              arguments["target"] == nil, arguments["scroll"] == nil,
              tool != "launch_app" || arguments["name"]?.asString() == app,
              let data = try? JSONEncoder().encode(arguments), data.count <= 320,
              let details = String(data: data, encoding: .utf8),
              !details.unicodeScalars.contains(where: { $0.properties.generalCategory == .format })
        else { return nil }
        let caution = tool == "swipe" ? "Swipes can reach a background window. Keep the full mirror visible. " : ""
        return caution + "In this Mac’s iPhone Mirroring window, verify that only \(app) is visible or being opened. "
            + "Refuse if uncertain.\nRequest: \(tool)\nArguments: \(details)"
    }

    static func approve(app: String, tool: String, arguments: [String: JSONValue]) -> Bool {
        guard let prompt = review(app: app, tool: tool, arguments: arguments),
              let question = OpenQuestion.open() else { return false }
        defer { withExtendedLifetime(question) {} }
        var response: CFOptionFlags = 0
        let result = CFUserNotificationDisplayAlert(
            30, CFOptionFlags(kCFUserNotificationCautionAlertLevel), nil, nil, nil,
            "Mirroir • iPhone access" as CFString, prompt as CFString,
            "Deny" as CFString, "Allow once" as CFString, nil, &response)
        return result == 0 && response == CFOptionFlags(kCFUserNotificationAlternateResponse)
    }
}
