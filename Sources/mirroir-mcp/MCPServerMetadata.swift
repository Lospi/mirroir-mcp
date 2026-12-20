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
// ABOUTME: Protocol revisions and metadata the MCP server advertises to clients.
// ABOUTME: Defines the modern identity and tool display metadata.

import HelperLib

extension MCPServer {
    /// Revisions that negotiate statelessly, carrying the protocol version in
    /// each request's `_meta`. Only these are meaningful in
    /// `_meta.io.modelcontextprotocol/protocolVersion`: naming an
    /// `initialize`-era revision there asks for a negotiation that revision has
    /// no concept of.
    static let modernProtocolVersions = ["2026-07-28"]

    /// Every revision this server serves, most recent first. `server/discover`
    /// advertises the whole list — a client reads the legacy entries to decide
    /// whether falling back to the `initialize` handshake is available.
    static var supportedProtocolVersions: [String] {
        modernProtocolVersions + legacyProtocolVersions
    }

    /// Reserved `_meta` keys of the modern (`2026-07-28`) revision. The first
    /// three ride on every client request; `serverInfo` is the canonical place
    /// for server identity on a result.
    enum MetaKey {
        static let protocolVersion = "io.modelcontextprotocol/protocolVersion"
        static let clientInfo = "io.modelcontextprotocol/clientInfo"
        static let clientCapabilities = "io.modelcontextprotocol/clientCapabilities"
        static let serverInfo = "io.modelcontextprotocol/serverInfo"
    }

    /// Server identity, which the spec says to report on every modern result.
    /// `Implementation` requires both `name` and `version`.
    static let serverInfo: JSONValue = .object([
        "name": .string("mirroir-mcp"),
        "version": .string(MirroirVersion.current),
    ])

    /// Tools a client with tool search should load before the model asks. Claude
    /// Code defers MCP tools and the model loads only those it already expects
    /// to use; measured on the iPhone, it never loaded run_steps by itself.
    static let alwaysLoadedTools: Set<String> = ["run_steps"]

    /// A tool's display name: its words capitalized, `describe_screen` as
    /// "Describe Screen". Derived from the name, so the two never disagree.
    static func title(for name: String) -> String {
        name.split(separator: "_").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }

    /// The `_meta` key Claude Code (2.1.285 and later) reads on a tools/list entry.
    static let alwaysLoadKey = "anthropic/alwaysLoad"
}
