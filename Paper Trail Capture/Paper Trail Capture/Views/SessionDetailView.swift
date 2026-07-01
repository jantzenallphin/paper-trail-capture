//
//  SessionDetailView.swift
//  Paper Trail Capture
//
//  One session: an editable name, a thumbnail grid of its pages, and actions to
//  add more pages (scan), share the folder (AirDrop), or delete the session.
//
//  The view keys off the session's stable `id` and reads the live snapshot from
//  the store on every render, so a rename (which changes the folder location) or
//  an append is always reflected, and there is no local copy that can drift out of
//  sync. If the session disappears (deleted here or elsewhere), the screen dismisses.
//

import SwiftUI

struct SessionDetailView: View {
    let sessionID: Session.ID

    @Environment(SessionStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var nameDraft = ""
    @State private var hasSeededName = false
    @State private var isShowingScanner = false
    @State private var isShowingShareSheet = false
    @State private var isConfirmingDelete = false
    @State private var errorMessage: String?

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 10)]

    private var session: Session? {
        store.sessions.first { $0.id == sessionID }
    }

    var body: some View {
        if let session {
            content(for: session)
        } else {
            // Session no longer exists — leave the detail screen.
            Color.clear.onAppear { dismiss() }
        }
    }

    private func content(for session: Session) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                nameField(for: session)
                pageContent(for: session)
            }
            .padding()
        }
        .navigationTitle(session.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        isShowingShareSheet = true
                    } label: {
                        Label("Share Session", systemImage: "square.and.arrow.up")
                    }
                    Button(role: .destructive) {
                        isConfirmingDelete = true
                    } label: {
                        Label("Delete Session", systemImage: "trash")
                    }
                } label: {
                    Label("Actions", systemImage: "ellipsis.circle")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            scanButton
        }
        .sheet(isPresented: $isShowingScanner) {
            DocumentScannerView(
                onComplete: { images in
                    isShowingScanner = false
                    appendPages(images)
                },
                onCancel: { isShowingScanner = false }
            )
            .ignoresSafeArea()
        }
        .sheet(isPresented: $isShowingShareSheet) {
            ShareSheet(items: [session.folderURL])
        }
        .confirmationDialog(
            "Delete “\(session.name)”?",
            isPresented: $isConfirmingDelete,
            titleVisibility: .visible
        ) {
            Button("Delete Session", role: .destructive, action: deleteSession)
        } message: {
            Text("This permanently removes the session and all \(session.pageCount) of its pages.")
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
        ) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .task { seedName(from: session) }
    }

    // MARK: - Subviews

    private func nameField(for session: Session) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("SESSION NAME")
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField("Session name", text: $nameDraft)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit(commitRename)
        }
    }

    @ViewBuilder
    private func pageContent(for session: Session) -> some View {
        let pages = store.pageURLs(for: session)
        if pages.isEmpty {
            ContentUnavailableView {
                Label("No Pages Yet", systemImage: "doc.viewfinder")
            } description: {
                Text("Tap Scan Pages to capture the first page of this session.")
            }
            .padding(.top, 40)
        } else {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(pages, id: \.self) { url in
                    PageThumbnail(url: url)
                        .aspectRatio(3.0 / 4.0, contentMode: .fill)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay {
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(.quaternary, lineWidth: 1)
                        }
                }
            }
        }
    }

    private var scanButton: some View {
        Button(action: { isShowingScanner = true }) {
            Label("Scan Pages", systemImage: "doc.viewfinder")
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .padding()
        .background(.bar)
    }

    // MARK: - Actions

    private func seedName(from session: Session) {
        guard !hasSeededName else { return }
        nameDraft = session.name
        hasSeededName = true
    }

    private func commitRename() {
        guard let session else { return }
        let trimmed = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != session.name else {
            nameDraft = session.name // revert an empty or unchanged edit
            return
        }
        do {
            let updated = try store.renameSession(session, to: trimmed)
            nameDraft = updated.name // reflect any collision suffix or sanitization
        } catch {
            nameDraft = session.name
            errorMessage = error.localizedDescription
        }
    }

    private func appendPages(_ images: [UIImage]) {
        guard let session, !images.isEmpty else { return }
        do {
            try store.appendPages(to: session, images: images)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteSession() {
        guard let session else { return }
        do {
            try store.deleteSession(session)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
