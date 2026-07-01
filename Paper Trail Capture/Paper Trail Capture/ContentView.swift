//
//  ContentView.swift
//  Paper Trail Capture
//
//  App root: owns the single `SessionStore`, hosts the session list inside a
//  `NavigationStack`, and routes to `SessionDetailView` for a selected session.
//  The store is injected into the environment so every screen shares one source
//  of truth.
//

import SwiftUI

struct ContentView: View {
    @State private var store = SessionStore()
    @State private var path: [Session] = []

    var body: some View {
        NavigationStack(path: $path) {
            SessionListView(path: $path)
                .navigationDestination(for: Session.self) { session in
                    SessionDetailView(sessionID: session.id)
                }
        }
        .environment(store)
    }
}

#Preview {
    ContentView()
}
