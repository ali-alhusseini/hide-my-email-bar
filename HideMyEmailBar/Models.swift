//
//  Models.swift
//  HideMyEmailBar
//
//  Created by Ali Alhusseini on 2026-12-16.
//

import Foundation

struct Alias: Identifiable, Codable, Hashable {
    let id: String              // Apple calls this "anonymousId"
    let address: String         // the @iCloud.com address, "hme" in Apple's JSON
    let label: String
    let note: String
    let isActive: Bool
    let forwardTo: String
    let createTimestamp: Int64 // milliseconds
    
    var createdAt: Date {
        Date(timeIntervalSince1970: Double(createTimestamp) / 1000)
    }
    
    /// Maps our property names to the keys in Apple's JSON
    enum CodingKeys: String, CodingKey {
        case id = "anonymousId"
        case address = "hme"
        case label, note, isActive
        case forwardTo = "forwardToEmail"
        case createTimestamp
    }
    
    func matches(_ query: String) -> Bool {
        [address, label, note].contains { $0.localizedCaseInsensitiveContains(query) }
    }
}

// A custom decoder lives in an extension so Swift still generates the
// memberwise initializer, Alias(id:address:label:...), which the samples use.
extension Alias {
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        address = try c.decode(String.self, forKey: .address)
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        isActive = try c.decodeIfPresent(Bool.self, forKey: .isActive) ?? true
        forwardTo = try c.decodeIfPresent(String.self, forKey: .forwardTo) ?? ""
        createTimestamp = try c.decodeIfPresent(Int64.self, forKey: .createTimestamp) ?? 0
    }
}

extension Alias {
    static let samples: [Alias] = [
        Alias(id: "1", address: "quiet-otter.0k@icloud.com", label: "Newsletter", note: "Tech news", isActive: true, forwardTo: "me@example.com", createTimestamp: 1_700_000_000_000),
        Alias(id: "2", address: "brave_maple_42@icloud.com", label: "Online shop", note: "", isActive: true, forwardTo: "me@example.com", createTimestamp: 1_710_000_000_000),
        Alias(id: "3", address: "sly.fox.17@icloud.com", label: "Old forum", note: "Deactivated", isActive: false, forwardTo: "me@example.com", createTimestamp: 1_690_000_000_000),
    ]
}

/// Everything that can go wrong, with messages fit to show the user
enum AppError: LocalizedError {
    case notSignedIn
    case sessionExpired
    case serviceUnavailable
    case dataAccessDisabled
    case badResponse(status: Int)
    case apiError(String)
    
    var errorDescription: String? {
        switch self {
        case .notSignedIn: "You're not signed in."
        case .sessionExpired: "Session expired. Sign in again."
        case .serviceUnavailable: "Hide My Email isn't available for this account."
        case .dataAccessDisabled: "Data access on iCloud.com is turned off."
        case .badResponse(let status): "Unexpected response from iCloud (HTTP \(status))."
        case .apiError(let message): message
        }
    }
}
