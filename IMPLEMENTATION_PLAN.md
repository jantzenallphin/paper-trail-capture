# Paper Trail Capture — Implementation Plan

> Copy this file into the `paper-trail-capture` repo as `IMPLEMENTATION_PLAN.md` so it's available to Claude in the new Conductor workspace.

## Context

`paper-trail` (https://github.com/jantzenallphin/paper-trail) is a multi-agent pipeline that turns photos of handwritten journal pages into committed markdown. Agent 1 is the OCR step. Per `docs/PLAN.md` §5 and GitHub issue #4, the OCR eval suite needs 12 representative journal images saved to `evals/agent1_ocr/images/` as `01.jpg`–`12.jpg`. Per `docs/v2-features.md` item #6, the long-term plan is a mobile companion app that captures journal pages and AirDrops them to the desktop.

This repo builds that mobile companion. The immediate use case is the 12-image eval set; the long-term use case is routine notebook capture feeding `inbox/` in the main repo. The app deliberately knows nothing about either destination — it only produces a folder of numbered JPEGs that the human files manually after AirDrop.

The secondary goal — equally important — is **learning iOS development end-to-end**: SwiftUI, VisionKit, code signing, sideloading on a free Apple Developer ID, the 7-day re-sign cadence.

## Locked decisions

| # | Decision |
|---|---|
| 1 | Custom iOS app (not Shortcuts, not Notes). Driver: learn iOS dev + foundation for v2 routine capture. |
| 2 | Sideload via **Xcode Free Provisioning** (personal Apple ID). 7-day re-sign cadence. Re-deploy from Mac weekly. |
| 3 | **Swift + SwiftUI** + **VisionKit** (`VNDocumentCameraViewController` wrapped in `UIViewControllerRepresentable`). |
| 4 | Output: user-named **session folder** containing `001.jpg`...`NNN.jpg` (zero-padded, capture order). Delivery: `UIActivityViewController` → AirDrop the folder. Mac-side filing is manual. |
| 5 | **Pause/resume = natural property of persistent sessions.** No explicit pause/resume UI. Sessions live in app sandbox until user deletes them. |
| 6 | **v1.0 MVP scope: Tier 1 + Tier 2 only** (session list, new session, scan, persist, resume, share, edit name, delete session, thumbnail grid, page count). No per-page edit/delete/reorder. No PDF, no iCloud, no metadata. |
| 7 | **JPEG, compression quality 0.9, native resolution.** No HEIC, no downsampling. |
| 8 | Repo: `jantzenallphin/paper-trail-capture` (note: `-capture`, not `-companion`). **Public**, **MIT** license. |
| 9 | iOS deployment target: **iOS 26.0**. iPhone only. |
| 10 | Bundle ID: `com.jantzenallphin.paper-trail-capture`. Display name: **Paper Trail Capture**. |
| 11 | Placeholder app icon for v1.0. Info.plist: `NSCameraUsageDescription` only. Swift 5.x language mode. Files-based persistence (no Core Data / SwiftData). |
| 12 | Cross-link: update `paper-trail/docs/v2-features.md` item #6 with a pointer to this repo. Done from the `paper-trail` workspace, not here. |
| 13 | Two Conductor workspaces: this repo gets its own; `paper-trail` keeps its own. The only cross-repo edit is the one-line link in #12. |

## Repo layout

```
paper-trail-capture/
├── PaperTrailCapture.xcodeproj/
├── PaperTrailCapture/
│   ├── PaperTrailCaptureApp.swift          @main entry point
│   ├── ContentView.swift                    Hosts SessionListView
│   ├── Views/
│   │   ├── SessionListView.swift           Launch screen: list of sessions, "New" button
│   │   ├── SessionDetailView.swift         One session: name field, thumbnails, "Add Pages", "Share", delete
│   │   └── DocumentScannerView.swift       UIViewControllerRepresentable wrapping VNDocumentCameraViewController
│   ├── Models/
│   │   └── Session.swift                   struct Session { id, name, createdAt, folderURL, pageCount }
│   ├── Services/
│   │   └── SessionStore.swift              CRUD over Documents/sessions/, JPEG encoding, counter logic
│   ├── Assets.xcassets/                     App icon (placeholder), accent color
│   └── Info.plist                           NSCameraUsageDescription
├── .gitignore                               (Xcode-specific patterns — see below)
├── LICENSE                                  (MIT)
├── README.md                                (build/sideload walkthrough, usage)
└── IMPLEMENTATION_PLAN.md                   (this file, after copy)
```

## Sequencing

The work splits into 6 phases. **Bold** = blocker for the next phase.

### Phase 0 — Pre-work (you, ~5 min)

Already done in grilling:
- [x] Locked all design decisions (see table above)
- [ ] Have GitHub CLI authenticated (`gh auth status` returns OK)
- [ ] Have Xcode 16+ installed and signed in with personal Apple ID under Settings → Accounts
- [ ] iPhone unlocked, connected to same WiFi as Mac (for AirDrop), recent backup
- [ ] Lightning/USB-C cable for first deploy

### Phase 1 — Repo + Xcode project skeleton (you, ~15 min) **[BLOCKER]**

This phase is yours alone because:
- `gh repo create` needs your auth
- Xcode's New Project wizard generates `project.pbxproj` (fragile format; not reliably hand-writeable)

Steps:

1. **Create GitHub repo:**
   ```bash
   gh repo create jantzenallphin/paper-trail-capture \
     --public \
     --license MIT \
     --description "iOS companion app for paper-trail: scan journal pages, AirDrop to Mac"
   ```

2. **Clone locally** (use Conductor to start a new workspace with this repo as its target, OR clone manually if you want to test that flow first):
   ```bash
   git clone git@github.com:jantzenallphin/paper-trail-capture.git ~/repos/paper-trail-capture
   cd ~/repos/paper-trail-capture
   ```

3. **Create Xcode project via wizard:**
   - Open Xcode → File → New → Project
   - iOS → App → Next
   - Product Name: `Paper Trail Capture`
   - Team: your personal Apple ID
   - Organization Identifier: `com.jantzenallphin`
   - (Bundle ID auto-becomes `com.jantzenallphin.Paper-Trail-Capture` — manually edit to `com.jantzenallphin.paper-trail-capture` in project settings after creation)
   - Interface: SwiftUI
   - Language: Swift
   - Storage: None
   - Include Tests: unchecked
   - Save into `~/repos/paper-trail-capture/` (so the `.xcodeproj` and source folder sit at repo root)

4. **In project settings (the blue project icon at the top of the file navigator):**
   - General tab: set Minimum Deployments → iOS 26.0
   - General tab: Supported Destinations → leave iPhone, **remove iPad and Mac**
   - General tab: Display Name → `Paper Trail Capture`
   - Signing & Capabilities tab: Team → your personal Apple ID, "Automatically manage signing" checked
   - Verify Bundle Identifier is exactly `com.jantzenallphin.paper-trail-capture`

5. **Copy this file** to the repo root as `IMPLEMENTATION_PLAN.md`.

6. **Commit and push the wizard-generated skeleton:**
   ```bash
   git add .
   git commit -m "Initial Xcode project skeleton from wizard"
   git push origin main
   ```

7. **Hand off:** Start a new Conductor workspace targeting `paper-trail-capture/main`. In that workspace, point Claude at `IMPLEMENTATION_PLAN.md` and ask it to begin Phase 2.

### Phase 2 — Source code scaffold (Claude in new workspace, ~1–2 hours of conversation)

Claude does the following, in order, with you reviewing each commit:

1. **Replace `.gitignore`** with the Xcode-specific pattern set (see "gitignore" section below).

2. **Edit `Info.plist`** to add:
   ```xml
   <key>NSCameraUsageDescription</key>
   <string>Paper Trail Capture uses the camera to scan journal pages.</string>
   ```

3. **Write `Models/Session.swift`** — see "Code outlines" below for the shape.

4. **Write `Services/SessionStore.swift`** — file-system CRUD, JPEG encoding at 0.9, counter logic.

5. **Write `Views/DocumentScannerView.swift`** — `UIViewControllerRepresentable` around `VNDocumentCameraViewController`.

6. **Write `Views/SessionListView.swift`** — launch screen.

7. **Write `Views/SessionDetailView.swift`** — per-session view with thumbnails, "Add Pages", "Share".

8. **Replace `ContentView.swift`** to host `SessionListView` in a `NavigationStack`.

9. **Update `PaperTrailCaptureApp.swift`** if needed.

10. **Write `README.md`** with the build/sideload walkthrough.

11. **Commit each meaningful chunk** so the git log tells the story of how the app was built (good for portfolio).

Verify: project still builds in Xcode (`Cmd-B`) after each commit. No device deploy yet.

### Phase 3 — First device deploy + cert trust (you, ~10 min) **[BLOCKER]**

1. Plug iPhone into Mac via USB.
2. In Xcode, top toolbar: select your iPhone as the run destination (not a simulator — VisionKit's document scanner doesn't work in simulator).
3. Press `Cmd-R` (Build & Run).
4. First time: Xcode will fail with "Could not launch — your developer is not trusted." On iPhone: Settings → General → VPN & Device Management → Developer App → tap your Apple ID → Trust.
5. Re-run from Xcode (`Cmd-R`). App should launch.
6. Smoke test: tap "New Session" → tap "Scan" → grant camera permission → scan one page → save → see thumbnail in detail view.

If this works, the toolchain is verified and the rest is iteration.

### Phase 4 — Iterate to Tier 1 MVP (Claude + you, alternating)

Tier 1 features (must work end-to-end before declaring v1.0 done):
- [ ] Session list shows existing sessions newest-first
- [ ] "New Session" creates a folder with default name `session-YYYY-MM-DD-HHMMSS`
- [ ] Scanner opens, captures N pages in one trip, returns to app
- [ ] Pages saved as `001.jpg`, `002.jpg`, ... in session folder
- [ ] Closing app and re-launching shows the session in the list
- [ ] Tapping session shows its pages
- [ ] "Add Pages" appends new captures (counter continues from `MAX(existing)+1`)
- [ ] "Share Session" presents AirDrop, transfers folder to Mac
- [ ] On Mac: folder lands in `~/Downloads/<session-name>/` with all `NNN.jpg` files in order

Each item is a commit. Run on device after each.

### Phase 5 — Tier 2 polish (Claude + you)

Tier 2 features:
- [ ] Editable session name in detail view
- [ ] Swipe-to-delete on session list
- [ ] Thumbnail grid in detail view (LazyVGrid, 3 columns)
- [ ] Page-count badge on each session row

Same loop: implement, build, run on device, verify.

### Phase 6 — Cross-link & wrap (Claude in original `paper-trail` workspace, ~5 min)

After v1.0 is working end-to-end:

1. In the `paper-trail` workspace, edit `docs/v2-features.md` item #6 to add a line:
   > **Implementation:** https://github.com/jantzenallphin/paper-trail-capture — v1.0 ships the capture+AirDrop flow used to build the OCR eval set (issue #4).
2. Optionally add a line to `docs/PLAN.md` §8 if helpful.
3. Commit + push to a branch + PR into `paper-trail/main`.

## Code outlines

These outlines are guides for the new-workspace Claude — they capture intent, not exact code. Use idiomatic SwiftUI; deviate where the language/framework wants you to.

### `Models/Session.swift`

```swift
import Foundation

struct Session: Identifiable, Hashable {
    let id: UUID
    var name: String          // user-editable, defaults to "session-YYYY-MM-DD-HHMMSS"
    let createdAt: Date
    let folderURL: URL        // Documents/sessions/<name>/
    var pageCount: Int        // derived from folderURL; refresh after capture
}
```

Pages are not modeled — they're just files in `folderURL`. The folder is the source of truth.

### `Services/SessionStore.swift`

Responsibilities:
- `sessionsDirectory: URL` — `Documents/sessions/` (create if missing)
- `loadAllSessions() -> [Session]` — scan `sessionsDirectory`, build `Session` for each subdirectory, sort by `createdAt` descending
- `createSession(name: String?) -> Session` — make folder with given or default name; collision strategy: append `-2`, `-3`, etc.
- `renameSession(_ session: Session, to newName: String) throws` — rename folder; update `Session.name` and `folderURL`
- `deleteSession(_ session: Session) throws` — remove folder recursively
- `appendPages(to session: Session, images: [UIImage]) throws -> Session` — for each `UIImage`: encode to JPEG quality 0.9, write to `folderURL/<nextIndex>.jpg` where `nextIndex = MAX(existing)+1` zero-padded to 3 digits
- `pageURLs(for session: Session) -> [URL]` — sorted by filename (lexicographic, which matches zero-padded numeric order)

Use `FileManager.default` throughout. No external deps.

### `Views/DocumentScannerView.swift`

```swift
import SwiftUI
import VisionKit

struct DocumentScannerView: UIViewControllerRepresentable {
    let onComplete: ([UIImage]) -> Void
    let onCancel: () -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController { ... }
    func updateUIViewController(...) { }

    class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        // Implement didFinishWith / didCancelWith / didFailWithError
        // didFinishWith: iterate scan.pageCount, extract images, call onComplete
    }

    func makeCoordinator() -> Coordinator { ... }
}
```

Present via `.sheet(isPresented:)` modifier in `SessionDetailView`.

### `Views/SessionListView.swift`

- `@State private var sessions: [Session] = []`
- On `.task`: `sessions = sessionStore.loadAllSessions()`
- `List` of sessions, each row: name + page-count badge + relative date
- `NavigationLink` to `SessionDetailView`
- Toolbar: "+ New Session" button → calls `sessionStore.createSession(name: nil)` → navigates to detail
- `.onDelete` for swipe-to-delete (Tier 2)

### `Views/SessionDetailView.swift`

- `@State private var session: Session`
- `@State private var isShowingScanner = false`
- `@State private var isShowingShareSheet = false`
- TextField bound to `session.name` (commits on submit, calls `sessionStore.renameSession`)
- `LazyVGrid` of thumbnails from `sessionStore.pageURLs(for: session)` — use `AsyncImage` or load via `UIImage(contentsOfFile:)`
- "Add Pages" button → `isShowingScanner = true`
- Scanner sheet: `DocumentScannerView(onComplete: { images in sessionStore.appendPages(...); isShowingScanner = false }, onCancel: { isShowingScanner = false })`
- "Share Session" button → `isShowingShareSheet = true`
- Share sheet: present `UIActivityViewController` with `[session.folderURL]` as activity items, AirDrop appears automatically

### `ContentView.swift` + `PaperTrailCaptureApp.swift`

```swift
@main
struct PaperTrailCaptureApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                SessionListView()
            }
        }
    }
}
```

Remove the default `ContentView` if it becomes vestigial, or repurpose it as `SessionListView`.

## .gitignore

```
# Xcode user state
*.xcuserstate
xcuserdata/
*.xcodeproj/xcuserdata/
*.xcodeproj/project.xcworkspace/xcuserdata/

# Build artifacts
build/
DerivedData/
*.o
*.dSYM/

# Swift Package Manager
.build/
.swiftpm/
Package.resolved

# macOS
.DS_Store

# CocoaPods / Carthage (not used, included for safety)
Pods/
Carthage/Build/

# Fastlane (not used)
fastlane/report.xml
fastlane/Preview.html
fastlane/screenshots/
```

## README.md content (target)

The README should make future-you self-sufficient after 6 months away. Sections:

1. **What it is** — one paragraph: "iOS companion app for the paper-trail journal-import pipeline. Scans pages with VisionKit's document scanner, saves them as sequential JPEGs in a session folder, AirDrops the folder to Mac."
2. **Why it exists** — link to paper-trail repo, link to issue #4, link to v2-features.md item #6.
3. **Requirements** — Apple Silicon Mac, Xcode 16+, iPhone running iOS 26+, free Apple ID, Lightning/USB-C cable.
4. **Build & sideload (first time)** — step-by-step: clone, open `.xcodeproj`, set Team in Signing tab, plug in iPhone, select as run destination, `Cmd-R`, trust dev cert on phone, re-run.
5. **Re-sign every 7 days** — same as above minus the trust-cert step. ~2 minutes weekly.
6. **Usage** — Open app → "New Session" → "Scan" → scan pages → tap Save in scanner → see thumbnails → tap "Share Session" → AirDrop to your Mac.
7. **Mac-side filing** — folder lands in `~/Downloads/<session-name>/`. For OCR eval set: move into `~/.../paper-trail/evals/agent1_ocr/images/`, rename `001.jpg`→`01.jpg`, etc. For routine: move into `inbox/`.
8. **Known limitations** — 7-day re-sign cadence (free Apple ID), 3-app sideload cap (free), no iCloud sync, iPhone only.
9. **Architecture** — brief: SwiftUI + VisionKit, files-based persistence, no external dependencies.
10. **License** — MIT.

## Verification (end-to-end smoke test for v1.0)

Run after Phase 4 completes:

1. Delete app from iPhone if previously installed.
2. From Xcode: `Cmd-R` → app launches with empty session list.
3. Tap "New Session" → session created with default name like `session-2026-05-25-143215` → detail view opens.
4. Tap "Scan" → grant camera permission on first run → scanner opens.
5. Scan 3 pages (any pages — handle the auto-edge detection, accept each).
6. Tap "Save" in scanner → return to detail view → see 3 thumbnails.
7. Hit iPhone home button → re-open app → session list shows the session with "3 pages" badge.
8. Tap session → see same 3 thumbnails.
9. Tap "Add Pages" → scan 2 more pages → save → see 5 thumbnails total.
10. Tap "Share Session" → AirDrop sheet appears → select your Mac.
11. On Mac: accept AirDrop → folder lands in `~/Downloads/session-2026-05-25-143215/`.
12. Open folder: `001.jpg` through `005.jpg`, all openable, in capture order. Sizes 2–5 MB each.
13. Open any image: it should be cleanly cropped (perspective corrected) by VisionKit.

If all 13 steps pass: v1.0 is done. Tag `v1.0` in git, write a one-paragraph release note in the README's "Releases" section (optional).

For the issue #4 use case specifically: capture 12 fixture pages covering the variance dimensions in the issue (neat/messy/cursive/printed/smudged/etc), AirDrop, move into `paper-trail/evals/agent1_ocr/images/`, rename `001.jpg`–`012.jpg` → `01.jpg`–`12.jpg`, commit to `paper-trail` with a message referencing issue #4. Close the issue.

## Out of scope (do not build in v1.0)

- Per-page delete/reorder/retake (deferred to v1.1)
- PDF export
- iCloud sync (requires paid Apple Developer Program for the entitlement)
- Camera Roll backup
- Per-page metadata, tags, notes
- Custom app icon design (placeholder for v1.0)
- Localization (English only)
- Unit/UI tests (manual on-device testing is the test for v1.0)
- CI on GitHub Actions (can't sign for-device without paid program; not worth syntactic-only checks for a solo app)
- Light/dark mode bespoke design (let SwiftUI defaults handle it)

## Risks & mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Free Apple ID hits 3-app sideload limit | Low (this is the only sideloaded app you're building) | If you hit it: Settings → General → VPN & Device Management → delete one. |
| 7-day re-sign forgotten, app expires mid-capture | Medium | Set a weekly reminder; capture sessions in one sitting; sessions persist in sandbox so even if app expires, re-deploying preserves data. |
| `VNDocumentCameraViewController` differs slightly across iOS 26 minor versions | Low | Test on your actual device; Apple is stable on this API since iOS 13. |
| AirDrop fails to send large session | Low | AirDrop handles GB-scale transfers; if it fails, share via Files app (Documents folder is accessible). |
| Xcode signing cert refresh fails (rare Apple ID glitch) | Low | Sign out / sign back in to Apple ID under Xcode Settings → Accounts; usually fixes it. |
| iPhone storage fills up from un-deleted sessions | Low (3 MB × few hundred pages = trivial) | Tier 2's swipe-to-delete in session list handles cleanup. |

## Reference links

- `paper-trail` main repo: https://github.com/jantzenallphin/paper-trail
- Issue #4 (12-image eval set): https://github.com/jantzenallphin/paper-trail/issues/4
- `paper-trail/docs/PLAN.md` §5 (Agent 1 OCR eval) and §8 (repo layout)
- `paper-trail/docs/v2-features.md` item #6 (Mobile capture app integration)
- Apple docs: VisionKit `VNDocumentCameraViewController`
- Apple docs: Free Apple Developer Program / Free Provisioning

