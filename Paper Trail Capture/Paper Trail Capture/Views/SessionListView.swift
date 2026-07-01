//
//  SessionListView.swift
//  Paper Trail Capture
//
//  Launch screen: every capture session, newest first, plus a button to start a
//  new one. Swipe-to-delete removes a session (and its folder) from here.
//

import SwiftUI

struct SessionListView: View {
    @Environment(SessionStore.self) private var store
    @Binding var path: [Session]

    @State private var errorMessage: String?

    var body: some View {
        Group {
            if store.sessions.isEmpty {
                // Full-screen centered empty state (not a List row, which would render
                // it in inset row chrome rather than filling the screen).
                ContentUnavailableView(
                    "No Sessions",
                    systemImage: "doc.viewfinder",
                    description: Text("Tap New Session to scan your first pages.")
                )
            } else {
                List {
                    ForEach(store.sessions) { session in
                        NavigationLink(value: session) {
                            SessionRow(session: session)
                        }
                    }
                    .onDelete(perform: deleteSessions)
                }
            }
        }
        .navigationTitle("Paper Trail Capture")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: newSession) {
                    Label("New Session", systemImage: "plus")
                }
            }
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
        ) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func newSession() {
        do {
            let session = try store.createSession()
            path.append(session)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteSessions(at offsets: IndexSet) {
        let targets = offsets.map { store.sessions[$0] }
        for session in targets {
            do {
                try store.deleteSession(session)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

/// One row: session name, relative created date, and a page-count badge.
private struct SessionRow: View {
    let session: Session

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "doc.text.image")
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(session.name)
                    .font(.headline)
                    .lineLimit(1)
                Text(session.createdAt, format: .relative(presentation: .named))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Text("\(session.pageCount)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(.quaternary, in: Capsule())
                .accessibilityLabel("^[\(session.pageCount) page](inflect: true)")
        }
        .padding(.vertical, 4)
    }
}
