//
//  AliasStore.swift
//  HideMyEmailBar
//
//  Created by Ali Alhusseini on 2026-12-18.
//

import AppKit
import Observation
import OSLog

@Observable
final class AliasStore {
    private(set) var aliases: [Alias] = []
    private(set) var isSignedIn = false
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var lastUpdated: Date?
    private(set) var copiedAddress: String?

    private let logger = Logger(subsystem: "local.hidemyemailbar", category: "store")

    init() {
        isSignedIn = !CookieVault.load().isEmpty
        loadCache()
    }

    // MARK: - Session

    func signIn(with cookies: [HTTPCookie]) async {
        do {
            try CookieVault.save(cookies)
            isSignedIn = true
            logger.info("Saved \(cookies.count) session cookies")
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signOut() {
        CookieVault.clear()
        try? FileManager.default.removeItem(at: cacheURL)
        aliases = []
        lastUpdated = nil
        errorMessage = nil
        isSignedIn = false
    }

    // MARK: - Loading

    /// Refreshes only if the data is more than five minutes old.
    func refreshIfStale() async {
        if let lastUpdated, Date.now.timeIntervalSince(lastUpdated) < 300 { return }
        await refresh()
    }

    func refresh() async {
        let cookies = CookieVault.load()
        guard !cookies.isEmpty else {
            isSignedIn = false
            return
        }
        guard !isLoading else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            let fresh = try await ICloudClient(cookies: cookies).fetchAliases()
            aliases = fresh.sorted { $0.createdAt > $1.createdAt }
            lastUpdated = .now
            errorMessage = nil
            saveCache()
        } catch AppError.sessionExpired {
            isSignedIn = false
            errorMessage = AppError.sessionExpired.localizedDescription
        } catch {
            logger.error("Refresh failed: \(error.localizedDescription, privacy: .public)")
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Copy

    func copy(_ alias: Alias) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(alias.address, forType: .string)

        copiedAddress = alias.address
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            if copiedAddress == alias.address { copiedAddress = nil }
        }
    }

    // MARK: - Offline cache

    private struct Cache: Codable {
        let aliases: [Alias]
        let savedAt: Date
    }

    /// Inside the sandbox this is ~/Library/Containers/<bundle id>/Data/Library/Application Support.
    private var cacheURL: URL {
        URL.applicationSupportDirectory.appending(path: "aliases.json")
    }

    private func saveCache() {
        do {
            try FileManager.default.createDirectory(at: .applicationSupportDirectory,
                                                    withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(Cache(aliases: aliases, savedAt: lastUpdated ?? .now))
            try data.write(to: cacheURL, options: .atomic)
        } catch {
            logger.error("Couldn't save cache: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func loadCache() {
        guard let data = try? Data(contentsOf: cacheURL),
              let cache = try? JSONDecoder().decode(Cache.self, from: data)
        else { return }
        aliases = cache.aliases
        lastUpdated = cache.savedAt
    }
}
