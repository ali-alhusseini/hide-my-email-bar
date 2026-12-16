//
//  ContentView.swift
//  HideMyEmailBar
//
//  Created by Ali Alhusseini on 2026-12-16.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack(spacing: 12) {
            Text("Hello from the menu bar")
                .font(.headline)
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding()
        .frame(width: 360, height: 440)
    }
}

#Preview {
    ContentView()
}
