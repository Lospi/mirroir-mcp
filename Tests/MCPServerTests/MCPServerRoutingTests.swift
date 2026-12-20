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
// ABOUTME: Tests for MCPServer JSON-RPC routing: initialize, tools/list, tools/call, ping, errors.
// ABOUTME: Verifies protocol version, capability negotiation, and error code compliance.

import XCTest
import HelperLib
@testable import mirroir_mcp

final class MCPServerRoutingTests: XCTestCase {

    func makeServer(skipPermissions: Bool = true) -> MCPServer {
        let policy = PermissionPolicy(skipPermissions: skipPermissions, config: nil)
        return MCPServer(policy: policy, transport: .stdio)
    }

    func makeRequest(method: String, id: RequestID? = .number(1), params: JSONValue? = nil) -> JSONRPCRequest {
        return JSONRPCRequest(jsonrpc: "2.0", id: id, method: method, params: params)
    }

    // MARK: - initialize

    func testInitializeReturnsProtocolVersionAndServerInfo() {
        let server = makeServer()
        let response = server.handleRequest(makeRequest(
            method: "initialize",
            params: .object(["protocolVersion": .string("2025-11-25")])
        ))

        guard let response else { return XCTFail("Expected response") }
        XCTAssertNil(response.error)
        guard case .object(let result) = response.result else {
            return XCTFail("Expected object result")
        }

        XCTAssertEqual(result["protocolVersion"], .string("2025-11-25"))

        guard case .object(let serverInfo) = result["serverInfo"] else {
            return XCTFail("Expected serverInfo object")
        }
        XCTAssertEqual(serverInfo["name"], .string("mirroir-mcp"))
        XCTAssertEqual(serverInfo["version"], .string(MirroirVersion.current))

        guard case .object(let capabilities) = result["capabilities"] else {
            return XCTFail("Expected capabilities object")
        }
        guard case .object(let tools) = capabilities["tools"] else {
            return XCTFail("Expected tools capability object")
        }
        XCTAssertTrue(tools.isEmpty)
    }

    func testInitializeNegotiatesClientVersion() {
        let server = makeServer()
        // Client requests 2024-11-05 — server supports it, should echo it back
        let response = server.handleRequest(makeRequest(
            method: "initialize",
            params: .object(["protocolVersion": .string("2024-11-05")])
        ))

        guard let response else { return XCTFail("Expected response") }
        guard case .object(let result) = response.result else {
            return XCTFail("Expected object result")
        }
        XCTAssertEqual(result["protocolVersion"], .string("2024-11-05"))
    }

    func testInitializeFallsBackToLatestForUnknownVersion() {
        let server = makeServer()
        // Client requests an unsupported version — server returns its latest
        let response = server.handleRequest(makeRequest(
            method: "initialize",
            params: .object(["protocolVersion": .string("9999-01-01")])
        ))

        guard let response else { return XCTFail("Expected response") }
        guard case .object(let result) = response.result else {
            return XCTFail("Expected object result")
        }
        XCTAssertEqual(result["protocolVersion"], .string("2025-11-25"))
    }

    func testInitializeWithNoParamsReturnsLatestVersion() {
        let server = makeServer()
        // No params at all — server returns its latest
        let response = server.handleRequest(makeRequest(method: "initialize"))

        guard let response else { return XCTFail("Expected response") }
        guard case .object(let result) = response.result else {
            return XCTFail("Expected object result")
        }
        XCTAssertEqual(result["protocolVersion"], .string("2025-11-25"))
    }

    // MARK: - tools/list

    func testToolsListWithNoToolsRegistered() {
        let server = makeServer()
        let response = server.handleRequest(makeRequest(method: "tools/list"))

        guard let response else { return XCTFail("Expected response") }
        XCTAssertNil(response.error)
        guard case .object(let result) = response.result,
              case .array(let tools) = result["tools"] else {
            return XCTFail("Expected tools array in result")
        }
        XCTAssertTrue(tools.isEmpty)
    }

    func testToolsListWithRegisteredTools() {
        let server = makeServer()
        server.registerTool(MCPToolDefinition(
            name: "test_tool",
            description: "A test tool",
            inputSchema: ["type": .string("object"), "properties": .object([:])],
            handler: { _ in .text("ok") }
        ))

        let response = server.handleRequest(makeRequest(method: "tools/list"))
        guard let response else { return XCTFail("Expected response") }
        guard case .object(let result) = response.result,
              case .array(let tools) = result["tools"] else {
            return XCTFail("Expected tools array")
        }
        XCTAssertEqual(tools.count, 1)

        guard case .object(let tool) = tools.first else {
            return XCTFail("Expected tool object")
        }
        XCTAssertEqual(tool["name"], .string("test_tool"))
        XCTAssertEqual(tool["description"], .string("A test tool"))
        var expected = PermissionPolicy.annotations(for: "test_tool")
        expected["title"] = .string("Test Tool")
        XCTAssertEqual(tool["annotations"], .object(expected))
    }

    func testEveryListedToolCarriesItsTitleAndEveryHint() {
        let server = MCPServer(policy: PermissionPolicy(skipPermissions: true, config: nil), transport: .stdio)
        for name in ["describe_screen", "tap", "press_home", "get_skill"] {
            server.registerTool(MCPToolDefinition(
                name: name, description: name, inputSchema: ["type": .string("object")],
                handler: { _ in .text("ok") }))
        }
        guard let response = server.handleRequest(makeRequest(method: "tools/list")),
              case .object(let result) = response.result,
              case .array(let tools) = result["tools"] else {
            return XCTFail("Expected tools array")
        }
        XCTAssertEqual(tools.count, 4)
        for case .object(let tool) in tools {
            guard case .object(let annotations) = tool["annotations"] else {
                return XCTFail("\(tool["name"] ?? .null) has no annotations")
            }
            XCTAssertEqual(annotations["title"], tool["title"])
            for hint in ["readOnlyHint", "destructiveHint", "idempotentHint", "openWorldHint"] {
                XCTAssertNotNil(annotations[hint], "\(tool["name"] ?? .null) leaves \(hint) to its default")
            }
        }
    }

    func testToolsListRespectsPermissionPolicy() {
        // Without skip-permissions, mutating tools are hidden
        let policy = PermissionPolicy(skipPermissions: false, config: nil)
        let server = MCPServer(policy: policy, transport: .stdio)

        server.registerTool(MCPToolDefinition(
            name: "tap",
            description: "Tap tool",
            inputSchema: ["type": .string("object")],
            handler: { _ in .text("ok") }
        ))
        server.registerTool(MCPToolDefinition(
            name: "screenshot",
            description: "Screenshot tool",
            inputSchema: ["type": .string("object")],
            handler: { _ in .text("ok") }
        ))

        let response = server.handleRequest(makeRequest(method: "tools/list"))
        guard let response else { return XCTFail("Expected response") }
        guard case .object(let result) = response.result,
              case .array(let tools) = result["tools"] else {
            return XCTFail("Expected tools array")
        }

        // Both private reads and inputs require grants.
        let toolNames = tools.compactMap { value -> String? in
            guard case .object(let obj) = value else { return nil }
            return obj["name"]?.asString()
        }
        XCTAssertFalse(toolNames.contains("screenshot"))
        XCTAssertFalse(toolNames.contains("tap"))
    }

    // MARK: - tools/call

    func testRedactionWithholdsPixelsAndCommonSecrets() {
        let privacy = MCPToolPrivacy(policy: PermissionPolicy(skipPermissions: true, config: nil), redactsText: true)
        let content = privacy.filter([
            .text("Code 123 456 user@example.org senha: hello"), .image("pixels", mimeType: "image/png"),
        ])
        guard case .text(let value) = content.first else { return XCTFail("Missing text") }
        for secret in ["123", "456", "example.org", "hello"] {
            XCTAssertFalse(value.contains(secret))
        }
        guard case .text("[image withheld]") = content.last else { return XCTFail("Leaked image") }
    }

    func testDiagnosticImageRequiresTheScreenshotGrant() {
        for allowsScreenshot in [false, true] {
            let config = PermissionConfig(allow: allowsScreenshot
                ? ["calibrate_component", "screenshot"] : ["calibrate_component"])
            let server = MCPServer(policy: PermissionPolicy(skipPermissions: false, config: config), transport: .stdio)
            server.registerTool(MCPToolDefinition(
                name: "calibrate_component", description: "Diagnosis", inputSchema: [:],
                handler: { _ in .image("pixels") }))
            let request = makeRequest(method: "tools/call", params: .object(["name": .string("calibrate_component")]))
            let expected: MCPContent = allowsScreenshot ? .image("pixels", mimeType: "image/png") : .text("[image withheld]")
            XCTAssertEqual(server.handleRequest(request)?.result?.member("content"), .array([expected.toJSON()]))
        }
    }

    func testForwardedResultsRespectClientFacingPrivacy() {
        let result: [String: JSONValue] = [
            "content": .array([
                MCPContent.text("Screen now: user@example.org").toJSON(),
                MCPContent.image("pixels", mimeType: "image/png").toJSON(),
            ]),
            "structuredContent": .object(["data": .string("pixels")]),
            "isError": .bool(false),
        ]
        let inputOnly = PermissionPolicy(skipPermissions: false, config: PermissionConfig(allow: ["tap"]))
        let privacy = MCPToolPrivacy(policy: inputOnly, redactsText: true)
        let filtered = privacy.filteredRemoteResult(result, tool: "calibrate_component")
        XCTAssertEqual(filtered["content"], .array([
            MCPContent.text("Screen now: [redacted]").toJSON(), MCPContent.text("[image withheld]").toJSON(),
        ]))
        XCTAssertNil(filtered["structuredContent"])
        XCTAssertEqual(privacy.filteredRemoteResult(result, tool: "tap")["content"],
                       .array([MCPContent.text("The remote tap completed.").toJSON()]))
    }

    func testScreenReportingActionsNeedTheSeparateScreenReadGrant() {
        let calls: [(String, [String: JSONValue])] = [
            ("run_steps", ["steps": .array([.string("tap: @15,20")])]),
            ("generate_skill", ["action": .string("capture")]),
            ("measure", ["until": .string("Home")]),
            ("tap", ["text": .string("Home")]),
            ("swipe", ["expect_change": .bool(true)]),
            ("press_key", ["expect": .string("Home")]),
        ]
        let policy = PermissionPolicy(skipPermissions: false, config: PermissionConfig(allow: calls.map { $0.0 }))
        let server = MCPServer(policy: policy, transport: .stdio)
        for (tool, args) in calls {
            server.registerTool(MCPToolDefinition(name: tool, description: tool, inputSchema: [:], handler: { _ in
                XCTFail("\(tool) should be refused before it runs")
                return .text("screen data")
            }))
            let request = makeRequest(method: "tools/call", params: .object(["name": .string(tool), "arguments": .object(args)]))
            let result = server.handleRequest(request)?.result
            XCTAssertEqual(result?.member("isError"), .bool(true), tool)
            guard case .array(let reply)? = result?.member("content"),
                  let message = reply.first?.member("text")?.asString() else { return XCTFail("Missing refusal") }
            XCTAssertTrue(message.contains("'describe_screen'"), message)
        }
    }

    func testTextGrantForcesImageOmission() {
        let policy = PermissionPolicy(skipPermissions: false, config: PermissionConfig(allow: ["describe_screen"]))
        let server = MCPServer(policy: policy, transport: .stdio)
        server.registerTool(MCPToolDefinition(
            name: "describe_screen", description: "OCR", inputSchema: ["type": .string("object")],
            handler: { args in
                XCTAssertEqual(args["omit_screenshot"], .bool(true))
                return .text("ok")
            }))
        let response = server.handleRequest(makeRequest(method: "tools/call", params: .object([
            "name": .string("describe_screen"), "arguments": .object(["omit_screenshot": .bool(false)]),
        ])))
        guard case .object(let result) = response?.result else { return XCTFail("Missing result") }
        XCTAssertNotEqual(result["isError"], .bool(true))
    }

    func testToolsCallMissingToolName() {
        let server = makeServer()
        let response = server.handleRequest(makeRequest(
            method: "tools/call",
            params: .object([:])
        ))

        guard let response else { return XCTFail("Expected response") }
        XCTAssertNotNil(response.error)
        XCTAssertEqual(response.error?.code, -32602)
        XCTAssertEqual(response.error?.message, "Missing tool name")
    }

    func testToolsCallUnknownTool() {
        let server = makeServer()
        let response = server.handleRequest(makeRequest(
            method: "tools/call",
            params: .object(["name": .string("nonexistent")])
        ))

        guard let response else { return XCTFail("Expected response") }
        XCTAssertNotNil(response.error)
        XCTAssertEqual(response.error?.code, -32602)
        XCTAssertTrue(response.error?.message.contains("Unknown tool") ?? false)
    }

    func testToolsCallDeniedTool() {
        let policy = PermissionPolicy(skipPermissions: false, config: nil)
        let server = MCPServer(policy: policy, transport: .stdio)

        server.registerTool(MCPToolDefinition(
            name: "tap",
            description: "Tap",
            inputSchema: ["type": .string("object")],
            handler: { _ in .text("tapped") }
        ))

        let response = server.handleRequest(makeRequest(
            method: "tools/call",
            params: .object(["name": .string("tap")])
        ))

        guard let response else { return XCTFail("Expected response") }
        // Denied tools return a result with isError=true, not a JSON-RPC error
        XCTAssertNil(response.error)
        guard case .object(let result) = response.result else {
            return XCTFail("Expected result object")
        }
        XCTAssertEqual(result["isError"], .bool(true))
    }

    func testToolsCallValidTool() {
        let server = makeServer()
        server.registerTool(MCPToolDefinition(
            name: "test_tool",
            description: "Test",
            inputSchema: ["type": .string("object")],
            handler: { args in
                let name = args["name"]?.asString() ?? "world"
                return .text("hello \(name)")
            }
        ))

        let response = server.handleRequest(makeRequest(
            method: "tools/call",
            params: .object([
                "name": .string("test_tool"),
                "arguments": .object(["name": .string("test")]),
            ])
        ))

        guard let response else { return XCTFail("Expected response") }
        XCTAssertNil(response.error)
        guard case .object(let result) = response.result,
              case .array(let content) = result["content"],
              case .object(let textObj) = content.first else {
            return XCTFail("Expected content array with text object")
        }
        XCTAssertEqual(textObj["text"], .string("hello test"))
        XCTAssertEqual(result["isError"], .bool(false))
    }

    // MARK: - ping

    func testPingReturnsEmptyResult() {
        let server = makeServer()
        let response = server.handleRequest(makeRequest(method: "ping"))

        guard let response else { return XCTFail("Expected response") }
        XCTAssertNil(response.error)
        guard case .object(let result) = response.result else {
            return XCTFail("Expected empty object")
        }
        XCTAssertTrue(result.isEmpty)
    }

    // MARK: - Unknown method

    func testUnknownMethodReturnsError() {
        let server = makeServer()
        let response = server.handleRequest(makeRequest(method: "bogus/method"))

        guard let response else { return XCTFail("Expected response") }
        XCTAssertNotNil(response.error)
        XCTAssertEqual(response.error?.code, -32601)
        XCTAssertTrue(response.error?.message.contains("Method not found") ?? false)
    }

    // MARK: - Notifications (no id → no response)

    func testNotificationWithNoIdReturnsNil() {
        let server = makeServer()
        // Notifications have no id — spec says MUST NOT respond
        let response = server.handleRequest(makeRequest(
            method: "notifications/initialized",
            id: nil
        ))
        XCTAssertNil(response, "Notifications must not produce a response")
    }

    func testAnyNotificationWithNoIdReturnsNil() {
        let server = makeServer()
        // Any method sent without an id is a notification
        let response = server.handleRequest(makeRequest(
            method: "notifications/cancelled",
            id: nil
        ))
        XCTAssertNil(response, "All notifications (no id) must not produce a response")
    }

}
