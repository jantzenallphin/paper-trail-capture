//
//  SessionStore.swift
//  Paper Trail Capture
//
//  File-system backed store for capture sessions. Everything lives under
//  Documents/sessions/<name>/, one folder per session, with pages written as
//  zero-padded 001.jpg, 002.jpg, … in capture order. There is no database and
//  no metadata sidecar — the folder tree *is* the model. `sessions` is kept
//  sorted newest-first and is the source of truth the UI observes.
//

import Foundation
import Observation
import UIKit

@Observable
@MainActor
final class SessionStore {
    /// All sessions on disk, newest first. Mutations keep this in sync so the UI updates.
    private(set) var sessions: [Session] = []

    private let fileManager = FileManager.default
    private let jpegQuality: CGFloat = 0.9

    init() {
        try? createSessionsDirectoryIfNeeded()
        reload()
    }

    // MARK: - Locations

    /// `Documents/sessions/`, created on first use.
    var sessionsDirectory: URL {
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("sessions", isDirectory: true)
    }

    private func createSessionsDirectoryIfNeeded() throws {
        try fileManager.createDirectory(at: sessionsDirectory, withIntermediateDirectories: true)
    }

    // MARK: - Loading

    /// Rebuild `sessions` from disk.
    func reload() {
        sessions = loadAllSessions()
    }

    /// Scan `sessionsDirectory`, build a `Session` for each subdirectory, newest first.
    func loadAllSessions() -> [Session] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .creationDateKey]
        guard let entries = try? fileManager.contentsOfDirectory(
            at: sessionsDirectory,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let loaded: [Session] = entries.compactMap { url in
            let values = try? url.resourceValues(forKeys: Set(keys))
            guard values?.isDirectory == true else { return nil }
            return makeSession(folderURL: url, createdAt: values?.creationDate)
        }

        return loaded.sorted { $0.createdAt > $1.createdAt }
    }

    // MARK: - Mutations

    /// Create a new session folder. `name` nil → default `session-YYYY-MM-DD-HHMMSS`.
    /// Name collisions get `-2`, `-3`, … appended.
    @discardableResult
    func createSession(name: String? = nil) throws -> Session {
        try createSessionsDirectoryIfNeeded()
        let baseName = sanitized(name) ?? Self.defaultSessionName(for: Date())
        let folderURL = uniqueFolderURL(forName: baseName)
        try fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true)

        let created = makeSession(id: UUID(), folderURL: folderURL, createdAt: Date())
        sessions.insert(created, at: 0) // freshly created → newest
        return created
    }

    /// Rename a session's folder, returning the updated snapshot. A no-op if the
    /// sanitized name is unchanged. On collision the new folder gets `-2`, `-3`, …
    @discardableResult
    func renameSession(_ session: Session, to newName: String) throws -> Session {
        guard let target = sanitized(newName), target != session.name else { return session }

        let destination = uniqueFolderURL(forName: target)
        try fileManager.moveItem(at: session.folderURL, to: destination)

        // Same id → the pushed navigation value stays valid across the rename.
        let updated = makeSession(id: session.id, folderURL: destination, createdAt: session.createdAt)
        replace(session, with: updated)
        return updated
    }

    /// Delete a session folder and everything inside it.
    func deleteSession(_ session: Session) throws {
        try fileManager.removeItem(at: session.folderURL)
        sessions.removeAll { $0.id == session.id }
    }

    /// Encode each image as JPEG (quality 0.9) and append as the next `NNN.jpg`.
    /// Numbering continues from `MAX(existing) + 1`, so counts survive relaunch and
    /// appending to an existing session. Returns the refreshed snapshot.
    ///
    /// Encoding runs synchronously on the main actor. That's fine for a typical trip
    /// (a few pages) but a large batch — e.g. the 12-page eval set — briefly hitches
    /// the UI when the scanner dismisses. Moving native-resolution encoding off-main
    /// (v1.1) means threading non-Sendable `UIImage`s across an actor boundary, so it
    /// is deliberately deferred rather than half-solved here.
    @discardableResult
    func appendPages(to session: Session, images: [UIImage]) throws -> Session {
        guard !images.isEmpty else { return session }

        var nextIndex = nextPageIndex(in: session.folderURL)
        for image in images {
            guard let data = image.jpegData(compressionQuality: jpegQuality) else {
                throw SessionStoreError.jpegEncodingFailed
            }
            let fileURL = session.folderURL.appendingPathComponent(Self.pageFileName(nextIndex))
            try data.write(to: fileURL, options: .atomic)
            nextIndex += 1
        }

        let updated = makeSession(id: session.id, folderURL: session.folderURL, createdAt: session.createdAt)
        replace(session, with: updated)
        return updated
    }

    // MARK: - Pages

    /// Page image URLs for a session, in capture order.
    func pageURLs(for session: Session) -> [URL] {
        pageURLs(in: session.folderURL)
    }

    // MARK: - Private helpers

    /// Build a `Session` snapshot for a folder. On a fresh load the caller passes a
    /// new `UUID`; a rename/append passes the existing session's id to preserve identity.
    private func makeSession(id: UUID = UUID(), folderURL: URL, createdAt: Date?) -> Session {
        Session(
            id: id,
            name: folderURL.lastPathComponent,
            createdAt: createdAt ?? .distantPast,
            folderURL: folderURL,
            pageCount: pageURLs(in: folderURL).count
        )
    }

    private func pageURLs(in folderURL: URL) -> [URL] {
        guard let entries = try? fileManager.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return entries
            .filter { $0.pathExtension.lowercased() == "jpg" }
            .sorted { pageIndex(of: $0) < pageIndex(of: $1) }
    }

    private func nextPageIndex(in folderURL: URL) -> Int {
        let highest = pageURLs(in: folderURL).map { pageIndex(of: $0) }.max() ?? 0
        return highest + 1
    }

    /// Numeric value of a page file's name (`007.jpg` → 7); 0 if unparseable.
    private func pageIndex(of url: URL) -> Int {
        Int(url.deletingPathExtension().lastPathComponent) ?? 0
    }

    private static func pageFileName(_ index: Int) -> String {
        String(format: "%03d.jpg", index)
    }

    /// Trim whitespace and strip path separators; nil if empty after cleaning.
    private func sanitized(_ name: String?) -> String? {
        guard let name else { return nil }
        let cleaned = name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        return cleaned.isEmpty ? nil : cleaned
    }

    /// A folder URL for `name`, appending `-2`, `-3`, … until it doesn't collide.
    private func uniqueFolderURL(forName name: String) -> URL {
        var candidate = sessionsDirectory.appendingPathComponent(name, isDirectory: true)
        var suffix = 2
        while fileManager.fileExists(atPath: candidate.path) {
            candidate = sessionsDirectory.appendingPathComponent("\(name)-\(suffix)", isDirectory: true)
            suffix += 1
        }
        return candidate
    }

    private func replace(_ old: Session, with new: Session) {
        if let index = sessions.firstIndex(where: { $0.id == old.id }) {
            sessions[index] = new
        } else {
            sessions.append(new)
        }
        sessions.sort { $0.createdAt > $1.createdAt }
    }

    private static func defaultSessionName(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        return "session-\(formatter.string(from: date))"
    }
}

enum SessionStoreError: LocalizedError {
    case jpegEncodingFailed

    var errorDescription: String? {
        switch self {
        case .jpegEncodingFailed:
            return "Could not encode a scanned page as JPEG."
        }
    }
}
