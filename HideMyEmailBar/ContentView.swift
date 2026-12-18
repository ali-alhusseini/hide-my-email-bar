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
    
    private var results: [Alias] {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return store.aliases }
        return store.aliases.filter { $0.matches(q) }
    }
    
    var body: some View {
        VStack(spacing: 10) {
            TextField("Search", text: $query)
                .onSubmit(copyTopResult)
            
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
    }
    
    private func copyTopResult() {
        if let first = results.first { store.copy(first) }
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
