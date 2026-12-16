//
//  HideMyEmailBarApp.swift
//  HideMyEmailBar
//
//  Created by Ali Alhusseini on 2026-12-16.
//

import SwiftUI

@main
struct HideMyEmailBarApp: App {
    var body: some Scene {
        MenuBarExtra("Hide My Email", systemImage: "envelope.badge.shield.half.filled.fill") {
            ContentView()
        }
        .menuBarExtraStyle(.window)
    }
}
