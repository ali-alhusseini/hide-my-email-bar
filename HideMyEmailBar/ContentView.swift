//
//  ContentView.swift
//  HideMyEmailBar
//
//  Created by Ali Alhusseini on 2026-12-16.
//

import SwiftUI

struct ContentView: View {
    @Environment(AliasStore.self) private var store
    @State private var query = ""
    @Namespace private var glass
    
    private var header: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search", text: $query)
                    .textFieldStyle(.plain)
                    .onSubmit {
                        copyTopResult()
                    }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .glassBackground(in: .capsule)
            
            toolbar
        }
    }
    
    private var results: [Alias] {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return store.aliases }
        return store.aliases.filter { $0.matches(q) }
    }
    
    var body: some View {
        VStack(spacing: 10) {
            header
            if let message = store.errorMessage {
                errorBanner(message)
            }
            // Fill the space between header and footer, so the header stays at the
            // top even when the content (like an empty state) is short.
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            footer
        }
        .padding(12)
        .frame(width: 360, height: 440)
        .overlay(alignment: .bottom) { toast }
        .animation(.spring(duration: 0.3), value: store.copiedAddress)
        .task { await store.refreshIfStale() }
    }

    @ViewBuilder
    private var content: some View {
        if store.aliases.isEmpty && !store.isSignedIn {
            ContentUnavailableView {
                Label("Not signed in", systemImage: "person.crop.circle.badge.questionmark")
            } description: {
                Text("Sign in to iCloud.com to load your Hide My Email addresses.")
            } actions: {
                Button("Sign In…", action: showSignIn)
                    .prominentGlassButtonStyle()
            }
        } else if store.aliases.isEmpty && store.isLoading {
            ProgressView()
        } else if results.isEmpty {
            ContentUnavailableView.search(text: query)
        } else {
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(results) { alias in
                        AliasRow(alias: alias,
                                 isCopied: store.copiedAddress == alias.address) {
                            store.copy(alias)
                        }
                    }
                }
            }
        }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.callout)
            Spacer()
            if !store.isSignedIn {
                Button("Sign In…", action: showSignIn)
            }
        }
        .padding(10)
        .glassBackground(in: .rect(cornerRadius: 12), tint: .orange)
    }

    private var footer: some View {
        HStack {
            Text("^[\(store.aliases.count) address](inflect: true)")
            Spacer()
            if let lastUpdated = store.lastUpdated {
                Text("Updated \(lastUpdated, format: .relative(presentation: .named))")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
    
    private func copyTopResult() {
        if let first = results.first { store.copy(first) }
    }
}

// MARK: - Toolbar and toast

extension ContentView {
    @ViewBuilder
    private var toolbar: some View {
        if #available(macOS 26, *) {
            // Two glass shapes with the same union id render as one merged pill.
            GlassEffectContainer {
                HStack(spacing: 0) {
                    refreshButton
                        .glassEffect(.regular.interactive())
                        .glassEffectUnion(id: "toolbar", namespace: glass)
                    moreMenu
                        .glassEffect(.regular.interactive())
                        .glassEffectUnion(id: "toolbar", namespace: glass)
                }
            }
        } else {
            HStack(spacing: 0) {
                refreshButton
                moreMenu
            }
            .background(.regularMaterial, in: .capsule)
        }
    }

    private var refreshButton: some View {
        Button {
            Task { await store.refresh() }
        } label: {
            Group {
                if store.isLoading {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .frame(width: 30, height: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!store.isSignedIn || store.isLoading)
    }

    private var moreMenu: some View {
        Menu {
            if store.isSignedIn {
                Button("Sign Out", role: .destructive) { store.signOut() }
            } else {
                Button("Sign In…") { showSignIn() }
            }
            Divider()
            Button("Quit Hide My Email Bar") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        } label: {
            Image(systemName: "ellipsis")
                .frame(width: 30, height: 30)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
    }

    @ViewBuilder
    private var toast: some View {
        if store.copiedAddress != nil {
            Label("Copied", systemImage: "checkmark")
                .font(.callout.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .glassBackground(in: .capsule, tint: .green)
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
    
    private func showSignIn() {
        SignInWindowController.shared.show { cookies in
            Task { await store.signIn(with: cookies) }
        }
    }
}

struct AliasRow: View {
    let alias: Alias
    let isCopied: Bool
    let onCopy: () -> Void
    
    var body: some View {
        Button(action: onCopy) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(alias.label.isEmpty ? alias.address : alias.label)
                        .font(.headline)
                        .lineLimit(1)
                    Text(alias.address)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                Image(systemName: isCopied ? "checkmark.circle.fill" : "document.on.document")
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 28, height: 28)
                    .glassBackground(in: .circle, interactive: true)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(alias.isActive ? 1 : 0.5)
    }
}

#Preview {
    ContentView()
        .environment(AliasStore())
}
