//
//  AliasStore.swift
//  HideMyEmailBar
//
//  Created by Ali Alhusseini on 2026-12-18.
//

import AppKit
import Observation

@Observable
final class AliasStore {
    private(set) var aliases: [Alias] = Alias.samples
    private(set) var copiedAddress: String?
    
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
}
