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
        .padding(12)
        .frame(width: 360, height: 440)
        .overlay(alignment: .bottom) { toast }
        .animation(.spring(duration: 0.3), value: store.copiedAddress)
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
            // refresh
        } label: {
            Image(systemName: "arrow.clockwise")
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var moreMenu: some View {
        Menu {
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
