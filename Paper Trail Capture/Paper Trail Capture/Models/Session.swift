//
//  Session.swift
//  Paper Trail Capture
//
//  A capture session is a folder on disk under Documents/sessions/.
//  The folder is the single source of truth: its name is the session name,
//  its creation date is `createdAt`, and the zero-padded `NNN.jpg` files inside
//  are the pages, in capture order. `Session` is an immutable snapshot derived
//  from that folder — all mutations live on `SessionStore`, which hands back a
//  fresh snapshot. Pages themselves are deliberately not modeled (locked
//  decision: files are the model, no database, no metadata sidecar).
//

import Foundation

struct Session: Identifiable, Hashable {
    /// Stable in-memory identity. Assigned once when a folder is first loaded or
    /// created, and carried unchanged through renames/appends by `SessionStore`.
    /// This is what SwiftUI navigation and list diffing key off, so identity stays
    /// consistent even though the folder name (and thus `folderURL`) can change.
    let id: UUID
    let name: String
    let createdAt: Date
    let folderURL: URL
    let pageCount: Int

    // Identity is the UUID alone. This keeps a pushed navigation value valid across
    // a rename (which produces a new snapshot with the same id but a new folderURL),
    // so the detail screen never keys off a stale folder location.
    static func == (lhs: Session, rhs: Session) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
