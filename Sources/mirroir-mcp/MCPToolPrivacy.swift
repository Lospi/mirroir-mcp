/*
 * Copyright 2026 Async-IO.org
 *
 * Licensed under the Apache License, Version 2.0 (the "License"); you may not
 * use this file except in compliance with the License. You may obtain a copy of
 * the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software distributed
 * under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR
 * CONDITIONS OF ANY KIND, either express or implied. See the License for the
 * specific language governing permissions and limitations under the License.
 */
// ABOUTME: Enforces separate grants for screen text and pixels in tool replies.
// ABOUTME: Applies optional text redaction to local and forwarded tool results.

import Foundation
import HelperLib

struct MCPToolPrivacy: Sendable {
    private let allowsScreenText: Bool
    let withholdsImages: Bool
    private let redactsText: Bool

    init(
        policy: PermissionPolicy,
        redactsText: Bool = ProcessInfo.processInfo.environment["MIRROIR_REDACT_OUTPUT"] == "1"
    ) {
        self.redactsText = redactsText
        allowsScreenText = policy.checkTool("describe_screen") == .allowed
        withholdsImages = redactsText || policy.checkTool("screenshot") != .allowed
    }

    func arguments(for tool: String, from arguments: [String: JSONValue]) -> [String: JSONValue] {
        guard tool == "describe_screen", withholdsImages else { return arguments }
        var textOnly = arguments
        textOnly["omit_screenshot"] = .bool(true)
        return textOnly
    }

    /// These tools or options show the screen in their results even though the tool also sends input.
    static func requiresScreenText(_ tool: String, arguments: [String: JSONValue]) -> Bool {
        switch tool {
        case "generate_skill", "run_steps", "measure":
            return true
        case "tap", "swipe", "press_key":
            return arguments["expect"] != nil || arguments["expect_change"]?.asBool() == true
                || (tool == "tap" && arguments["text"] != nil)
        default:
            return false
        }
    }

    func filter(_ content: [MCPContent]) -> [MCPContent] {
        content.map { item in
            switch item {
            case .image where withholdsImages: return .text("[image withheld]")
            case .text(let text) where redactsText: return .text(Self.redact(text))
            default: return item
            }
        }
    }

    func forward(
        to remote: RemoteTarget, tool: String, arguments: [String: JSONValue], call: MCPCallControl
    ) -> [String: JSONValue] {
        DebugLog.log("remote", "\(tool) -> \(remote.name) at \(remote.url.absoluteString)")
        let transport = URLSessionRemoteTransport(isCancelled: { call.isCancelled })
        switch remote.call(tool: tool, arguments: arguments, transport: transport) {
        case .success(let result):
            return filteredRemoteResult(result, tool: tool)
        case .failure(let error):
            // Transport errors can contain a verbatim fragment of an unexpected response body.
            let message = withholdsImages ? "The remote tool call failed." : error.message
            return filteredRemoteResult([
                "content": .array([MCPContent.text(message).toJSON()]), "isError": .bool(true),
            ], tool: tool)
        }
    }

    func filteredRemoteResult(_ result: [String: JSONValue], tool: String) -> [String: JSONValue] {
        let isError = result["isError"]?.asBool() ?? false
        // Older servers include OCR in plain tap replies. Preserve the outcome without relaying those details.
        if !allowsScreenText, tool == "tap" {
            let summary = isError ? "The remote tap failed." : "The remote tap completed."
            return ["content": .array([MCPContent.text(summary).toJSON()]), "isError": .bool(isError)]
        }
        guard withholdsImages else { return result }
        // Forward only the supported text and image blocks while filtering. Other result fields
        // and content types can carry unfiltered data. The peer uses the legacy tool response.
        guard case .array(let blocks)? = result["content"] else {
            return ["content": .array([MCPContent.text("Remote tool returned no supported content.").toJSON()]),
                    "isError": .bool(true)]
        }
        let content: [MCPContent] = blocks.map { block in
            if block.member("type")?.asString() == "text", let text = block.member("text")?.asString() {
                return .text(text)
            }
            if block.member("type")?.asString() == "image" { return .text("[image withheld]") }
            return .text("[unsupported content withheld]")
        }
        return ["content": .array(filter(content).map { $0.toJSON() }), "isError": .bool(isError)]
    }

    /// Text matching is best effort because OCR may split a secret.
    private static func redact(_ text: String) -> String {
        let pattern = #"(?i)[^\s@]+@[^\s@]+|(?:\d[ -]?){4,}|(?:password|passcode|senha|token|otp)\s*[:=]\s*\S+"#
        return text.replacingOccurrences(of: pattern, with: "[redacted]", options: .regularExpression)
    }
}
