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
// ABOUTME: Reads permissions.json as it is now, so an owner's edit applies to the next call without a restart.
// ABOUTME: A file that cannot be read keeps the last lists that could, and says so; it never reads as "no rules".

import Foundation

/// What `permissions.json` says at one moment.
public struct PermissionReading: Sendable {
    /// The rules in force: the file's, or the last ones read while the file cannot be.
    public let config: PermissionConfig?
    /// Why the file cannot be read, naming it. Nil when it reads, or there is none.
    public let problem: String?

    public init(config: PermissionConfig?, problem: String? = nil, rulesUnknown: Bool = false) {
        self.config = config
        self.problem = problem
        self.rulesUnknown = rulesUnknown || (problem != nil && config == nil)
    }

    /// A file is there and no version of it was ever read: its lists are unknown, not empty.
    public let rulesUnknown: Bool
}

/// `permissions.json`, read again on every `current()`: owner grants with project restrictions.
public final class PermissionFile: @unchecked Sendable {
    // @unchecked Sendable: `lastRead` is under `lock`.

    private let paths: @Sendable () -> [String]
    private let lock = NSLock()
    private var lastRead: [String: PermissionConfig] = [:]

    /// - Parameter paths: Restriction files first, owner file last.
    public init(paths: @escaping @Sendable () -> [String] = { PermissionFile.defaultPaths }) {
        self.paths = paths
    }

    /// The project-local file, then the global one.
    public static var defaultPaths: [String] {
        [PermissionPolicy.localConfigDir, PermissionPolicy.globalConfigDir].map { $0 + "/permissions.json" }
    }

    /// Name every contributing file, or the owner file to create if neither exists.
    public static func pathInForce(_ paths: [String] = defaultPaths) -> String {
        var seen = Set<String>()
        let files = paths.filter { seen.insert($0).inserted && FileManager.default.fileExists(atPath: $0) }
        return (files.isEmpty ? [paths.last ?? ""] : files)
            .map { ($0 as NSString).abbreviatingWithTildeInPath }.joined(separator: " and ")
    }

    /// The rules in force now. A file the owner removed leaves no rules; one
    /// that is there and does not read leaves the last that did.
    public func current() -> PermissionReading {
        lock.withLock {
            var merged: PermissionConfig?
            var problems: [String] = []
            var seen = Set<String>()
            for path in paths().reversed() where seen.insert(path).inserted {
                let owner = seen.count == 1
                do {
                    let data = try Data(contentsOf: URL(fileURLWithPath: path))
                    lastRead[path] = try JSONDecoder().decode(PermissionConfig.self, from: data)
                } catch CocoaError.fileReadNoSuchFile {
                    lastRead[path] = nil
                } catch {
                    problems.append("\(path) cannot be read: \(Self.cause(error))")
                    guard lastRead[path] != nil else {
                        return PermissionReading(config: PermissionPolicy.closedConfig(merged),
                                                 problem: problems.joined(separator: ". "), rulesUnknown: true)
                    }
                }
                if let rules = lastRead[path] {
                    merged = owner ? rules : PermissionPolicy.restricting(merged, with: rules)
                }
            }
            return PermissionReading(config: merged, problem: problems.isEmpty ? nil : problems.joined(separator: ". "))
        }
    }

    /// What is wrong with the file, in words that lead to the place in it.
    private static func cause(_ error: Error) -> String {
        switch error {
        case DecodingError.typeMismatch(_, let context), DecodingError.valueNotFound(_, let context),
             DecodingError.keyNotFound(_, let context):
            let place = context.codingPath.map(\.stringValue).joined(separator: ".")
            return place.isEmpty ? context.debugDescription : "\(place): \(context.debugDescription)"
        case DecodingError.dataCorrupted(let context):
            let detail = (context.underlyingError as NSError?)?.userInfo[NSDebugDescriptionErrorKey] as? String
            return "it is not valid JSON" + (detail.map { " (\($0))" } ?? "")
        default:
            return error.localizedDescription
        }
    }
}
