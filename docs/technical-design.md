# Window Switcher Technical Design

## 1. Purpose

This document describes the engineering design for the macOS window switcher MVP.

It exists to:

- translate product behavior into implementable system structure
- define module boundaries and ownership
- define key interfaces and data models
- document execution flow and failure handling

This document is intentionally separate from `docs/product.md`.

## 2. Design Goals

The technical design should optimize for:

- correct window activation over broad feature scope
- clean separation between search, UI, and system integration
- debuggable behavior under macOS Accessibility constraints
- incremental delivery from core system capability to polished search UX

## 3. System Overview

The MVP system is a single macOS app composed of four layers:

```text
UI Layer
Application Layer
Domain Layer
Platform Layer
```

### 3.1 UI Layer

Responsible for:

- overlay presentation
- text input
- result list rendering
- keyboard navigation
- user feedback

### 3.2 Application Layer

Responsible for orchestration:

- reacting to hotkey invocation
- loading window snapshots
- parsing search queries
- running searches
- dispatching activation requests

### 3.3 Domain Layer

Responsible for stable business logic:

- query model
- window model
- ranking model
- activation outcome model
- history model

### 3.4 Platform Layer

Responsible for macOS-specific integration:

- global hotkey registration
- Accessibility permission checks
- window enumeration
- window focus and raise operations
- screen discovery
- persistence

## 4. Runtime Flow

### 4.1 Open Overlay

```text
Global hotkey
-> AppCoordinator.toggleOverlay()
-> Permission check
-> Load window snapshot
-> Enrich metadata
-> Build initial ranked list
-> Present overlay on active screen
```

### 4.2 Update Query

```text
User types
-> OverlayViewModel updates raw query
-> QueryParser parses raw query
-> SearchUseCase filters current snapshot
-> Ranked results returned
-> Overlay UI refreshes list
```

### 4.3 Activate Window

```text
User presses Enter
-> OverlayViewModel resolves highlighted result
-> ActivateWindowUseCase executes
-> Verify target still exists
-> Restore if minimized
-> Activate app
-> Raise target window
-> Verify focus outcome
-> Record success in usage history
-> Dismiss overlay
```

## 5. Module Breakdown

The codebase should be organized around the following primary modules.

## 5.1 AppCoordinator

Responsibility:

- top-level application orchestration
- wiring services together
- responding to hotkey events
- deciding whether to show permission guidance or search overlay

It should not contain:

- query parsing logic
- ranking logic
- direct Accessibility code

Suggested interface:

```swift
protocol AppCoordinating: AnyObject {
    func start()
    func toggleOverlay()
}
```

## 5.2 OverlayWindowController

Responsibility:

- manage the floating panel lifecycle
- position the overlay on the active screen
- host the SwiftUI content
- forward presentation and dismissal events

Suggested interface:

```swift
protocol OverlayPresenting: AnyObject {
    func show()
    func hide()
    func update(state: OverlayViewState)
}
```

## 5.3 OverlayViewModel

Responsibility:

- own overlay interaction state
- manage raw query text
- manage selected result index
- invoke search and activation use cases
- expose view-ready state to SwiftUI

Suggested interface:

```swift
@MainActor
protocol OverlayViewModeling: ObservableObject {
    var state: OverlayViewState { get }
    func onAppear()
    func onQueryChanged(_ text: String)
    func moveSelectionUp()
    func moveSelectionDown()
    func confirmSelection() async
    func dismiss()
}
```

## 5.4 QueryParser

Responsibility:

- parse raw user input into a stable internal query representation
- reject or normalize unsupported syntax

Rules:

- only `/win` is valid in MVP
- tokens not in `key:value` form become free-text terms
- unknown keys should be treated as invalid filters or plain terms based on the chosen parser strategy; pick one rule and keep it stable

Suggested interface:

```swift
protocol QueryParsing {
    func parse(_ raw: String) -> WindowQuery
}
```

## 5.5 SearchUseCase

Responsibility:

- combine query parsing result, window snapshot, and usage history
- return ranked result items for display

Suggested interface:

```swift
protocol SearchUsing {
    func search(query: WindowQuery, in windows: [WindowRecord]) -> [WindowSearchResult]
}
```

## 5.6 SearchEngine

Responsibility:

- filter candidate windows
- compute ranking scores
- generate search result models

This module should remain pure and deterministic.

Suggested interface:

```swift
protocol WindowSearching {
    func evaluate(query: WindowQuery, windows: [WindowRecord], history: UsageHistory) -> [WindowSearchResult]
}
```

## 5.7 WindowDiscoveryService

Responsibility:

- enumerate running applications
- enumerate candidate windows through Accessibility APIs
- return raw window records for search

Important constraints:

- include standard windows
- include minimized windows
- exclude clearly non-switchable UI elements where possible

Suggested interface:

```swift
protocol WindowDiscovering {
    func snapshotWindows() throws -> [DiscoveredWindow]
}
```

## 5.8 WindowMetadataResolver

Responsibility:

- convert raw discovered windows into normalized domain records
- derive screen membership
- normalize missing titles
- optionally enrich metadata like working directory

Suggested interface:

```swift
protocol WindowMetadataResolving {
    func resolve(_ windows: [DiscoveredWindow]) -> [WindowRecord]
}
```

## 5.9 ActivateWindowUseCase

Responsibility:

- execute the user-visible activation contract
- coordinate verification, restoration, raise, and history update

Suggested interface:

```swift
protocol WindowActivatingUseCase {
    func activate(_ window: WindowRecord) async -> ActivationResult
}
```

## 5.10 WindowActivationService

Responsibility:

- perform macOS-specific activation operations
- unminimize windows when needed
- activate owning app
- raise the target window
- verify focus result

Suggested interface:

```swift
protocol WindowActivating {
    func activate(_ target: WindowTarget) async -> ActivationResult
}
```

## 5.11 PermissionService

Responsibility:

- check Accessibility authorization state
- trigger the system prompt when needed

Suggested interface:

```swift
protocol PermissionChecking {
    func accessibilityStatus() -> AccessibilityStatus
    func requestAccessibilityPermission()
}
```

## 5.12 UsageHistoryStore

Responsibility:

- persist activation history
- expose history signals to ranking

Suggested interface:

```swift
protocol UsageHistoryStoring {
    func load() -> UsageHistory
    func recordActivation(windowID: WindowID, queryFingerprint: String, at date: Date)
}
```

## 5.13 ScreenService

Responsibility:

- identify active screen for overlay placement
- resolve a window frame to a screen

Suggested interface:

```swift
protocol ScreenProviding {
    func currentActiveScreen() -> ScreenDescriptor?
    func screen(for frame: CGRect?) -> ScreenDescriptor?
    func allScreens() -> [ScreenDescriptor]
}
```

## 6. Proposed Directory Structure

```text
Sources/
  App/
  UI/
  Application/
  Domain/
  Platform/
  Persistence/
  Support/
```

Suggested sub-structure:

```text
Sources/
  App/
    AppCoordinator.swift
    WindowSwitcherApp.swift

  UI/
    Overlay/
      OverlayPanelController.swift
      OverlayView.swift
      OverlayViewModel.swift
      ResultRowView.swift

  Application/
    Search/
      SearchUseCase.swift
    Activation/
      ActivateWindowUseCase.swift

  Domain/
    Models/
      WindowRecord.swift
      WindowQuery.swift
      WindowSearchResult.swift
      ActivationResult.swift
      UsageHistory.swift
    Search/
      SearchEngine.swift
      SearchScorer.swift
      QueryParser.swift

  Platform/
    Accessibility/
      AXWindowDiscoveryService.swift
      AXWindowActivationService.swift
      AccessibilityPermissionService.swift
    Hotkey/
      GlobalHotkeyService.swift
    Screens/
      ScreenService.swift

  Persistence/
    UsageHistoryStore.swift

  Support/
    Logging.swift
```

## 7. Core Data Models

## 7.1 WindowQuery

```swift
struct WindowQuery: Equatable {
    let command: QueryCommand
    let terms: [String]
    let app: String?
    let title: String?
    let screen: String?
    let isValid: Bool
    let raw: String
}

enum QueryCommand: Equatable {
    case win
}
```

Notes:

- `isValid` supports graceful UI handling for malformed input
- `raw` supports logging and query fingerprinting

## 7.2 DiscoveredWindow

This is the raw platform-facing model returned by the Accessibility discovery layer.

```swift
struct DiscoveredWindow: Hashable {
    let axWindowID: String
    let pid: pid_t
    let appName: String
    let bundleID: String?
    let title: String?
    let frame: CGRect?
    let isMinimized: Bool
}
```

## 7.3 WindowRecord

This is the normalized search and activation model used by the rest of the app.

```swift
struct WindowRecord: Identifiable, Hashable {
    let id: WindowID
    let platformRef: WindowPlatformReference
    let pid: pid_t
    let appName: String
    let bundleID: String?
    let title: String
    let isMinimized: Bool
    let frame: CGRect?
    let screen: ScreenDescriptor?
    let workingDir: String?
}
```

## 7.4 WindowPlatformReference

```swift
struct WindowPlatformReference: Hashable {
    let axWindowID: String
    let pid: pid_t
}
```

This keeps the platform identity separate from the normalized record.

## 7.5 ScreenDescriptor

```swift
struct ScreenDescriptor: Hashable {
    let id: String
    let index: Int
    let name: String
    let frame: CGRect
}
```

## 7.6 WindowSearchResult

```swift
struct WindowSearchResult: Identifiable, Hashable {
    let id: WindowID
    let window: WindowRecord
    let score: Double
    let matchReasons: [MatchReason]
}
```

## 7.7 ActivationResult

```swift
enum ActivationResult: Equatable {
    case success
    case permissionDenied
    case targetNotFound
    case appActivationFailed
    case windowRaiseFailed
    case focusVerificationFailed
    case unknown(String)
}
```

## 7.8 UsageHistory

```swift
struct UsageHistory: Codable, Equatable {
    var windows: [String: WindowUsageRecord]
    var queryPreferences: [String: String]
}

struct WindowUsageRecord: Codable, Equatable {
    let windowID: String
    let activationCount: Int
    let lastActivatedAt: Date
}
```

## 7.9 OverlayViewState

```swift
struct OverlayViewState: Equatable {
    let queryText: String
    let results: [WindowSearchResult]
    let selectedIndex: Int?
    let permissionState: AccessibilityStatus
    let errorMessage: String?
    let isLoading: Bool
}
```

## 8. Search Design

## 8.1 Parsing Strategy

The parser should be simple and stable.

Recommended behavior:

- trim leading and trailing whitespace
- if input is empty after trim, treat it as default `/win`
- if input starts with `/win`, parse command and tokens
- if input does not start with `/`, still interpret it as `/win <raw text>` for usability, or reject it explicitly; choose one policy and document it in code comments

For MVP, the lower-risk choice is:

- accept bare input as equivalent to `/win <input>`

This reduces friction without changing product semantics.

## 8.2 Matching Strategy

Matching should happen over normalized lowercase strings.

Fields:

- `appName`
- `title`
- `workingDir` if present
- `screen.name`
- `screen.index`

Filtering logic:

- explicit field filters must match their fields
- all free-text terms must match somewhere in the combined searchable fields

## 8.3 Scoring Strategy

Recommended first-pass scoring:

```text
+ app exact match
+ app prefix match
+ title exact or prefix match
+ title substring match
+ workingDir substring match
+ recent activation bonus
+ query preference bonus
- minimized penalty
```

Implementation note:

- keep the first scorer additive and transparent
- avoid ML-like or opaque tuning in MVP

## 9. Discovery Design

## 9.1 Data Sources

Primary sources:

- `NSWorkspace` for running application metadata
- `AXUIElement` for window enumeration and window attributes

Needed Accessibility attributes include:

- title
- minimized state
- position
- size
- focused/main window where available

## 9.2 Discovery Pipeline

```text
List running apps
-> Skip background-only or clearly irrelevant processes
-> Build app AX reference
-> Enumerate app windows
-> Read attributes per window
-> Build DiscoveredWindow list
```

## 9.3 Filtering During Discovery

Discovery should avoid over-filtering. Prefer to keep borderline windows in discovery and exclude them later only if they cause obvious UX issues.

MVP exclusion candidates:

- windows with unusable platform references
- windows belonging to the switcher app itself
- non-interactive or zero-size artifacts when clearly detectable

## 10. Metadata Resolution Design

## 10.1 Title Normalization

Rules:

- use the Accessibility title when present and non-empty
- otherwise use `(Untitled Window)`

## 10.2 Screen Resolution

Resolve the owning screen from the window frame.

Recommended algorithm:

1. calculate the intersection area between the window frame and each screen frame
2. choose the screen with the largest intersection
3. if no frame exists, keep screen as unknown

## 10.3 Working Directory Enrichment

MVP default:

- set `workingDir = nil`

Future extension:

- add app-specific metadata adapters behind a separate protocol

Suggested future interface:

```swift
protocol WindowMetadataAdapting {
    func workingDirectory(for window: WindowRecord) -> String?
}
```

This should not be implemented in the MVP critical path unless needed.

## 11. Activation Design

## 11.1 Activation Contract

The activation pipeline is successful only if:

- the target application is active
- the target window is frontmost
- keyboard focus lands in the intended window

## 11.2 Activation Pipeline

Recommended sequence:

```text
1. Re-resolve target window reference
2. If minimized, clear minimized state
3. Activate owning application
4. Raise target window
5. Set focused/main window if API path supports it
6. Verify resulting focused app and window
7. Retry once if verification fails
```

## 11.3 Verification

Verification should check:

- foreground application pid matches target pid
- target window still exists
- focused or main window is the expected target where available

If exact focused-window verification is not possible for some apps, use best available evidence and log the downgrade.

## 11.4 Retry Policy

Recommended MVP retry policy:

- at most 1 automatic retry
- short delay between attempt and verification
- no infinite retries

## 12. Permission Handling

Behavior:

- on app start, permission may be checked passively
- on first meaningful invocation, if missing, show permission guidance state
- avoid repeatedly triggering system prompts once the user has declined in the current session

Suggested status model:

```swift
enum AccessibilityStatus: Equatable {
    case authorized
    case denied
    case notDetermined
}
```

## 13. Persistence Design

## 13.1 Storage Format

MVP recommendation:

- store usage history as JSON in Application Support

Reason:

- simple to inspect
- sufficient for low-volume local state
- easy to replace later

## 13.2 Persistence Rules

- failed activations do not update history
- history writes should be async or buffered to avoid blocking UI
- corrupted history should fall back to empty state

## 14. Error Handling

The system should represent errors explicitly rather than relying only on logs.

Expected categories:

- permission unavailable
- discovery failure
- stale target
- activation failure
- verification failure

UI handling guidance:

- transient failures should appear as lightweight overlay messages
- permission failures should switch overlay into a clear instructional state

## 15. Logging and Diagnostics

Recommended log points:

- hotkey invocation
- permission state at invocation
- number of windows discovered
- parsed query
- number of search results
- activation target
- activation outcome
- retry occurrences

Logs should help answer:

- did discovery succeed
- did search return what we expected
- did activation fail before or after app activation

## 16. Testing Strategy

## 16.1 Unit Tests

Focus on deterministic logic:

- query parsing
- token normalization
- filtering logic
- scoring logic
- history bonus calculation

## 16.2 Integration Tests

Focus on app-level orchestration where feasible:

- overlay state transitions
- permission-state presentation
- activation pipeline behavior using mocked platform services

## 16.3 Manual Validation Matrix

Must manually validate:

- single display normal window activation
- multi-display target activation
- minimized window restoration
- multiple windows of the same app
- windows with missing title
- no permission flow

## 17. Open Technical Risks

### 17.1 Accessibility API Variability

Different apps may expose window data inconsistently.

Mitigation:

- normalize missing values
- verify activation results
- keep logs detailed

### 17.2 Window Identity Stability

Window references may become stale between search and activation.

Mitigation:

- re-resolve where needed
- fail safely if target disappears

### 17.3 Multi-Display Focus Ambiguity

Some apps may activate without clearly exposing focused window state.

Mitigation:

- verify at app and window level where available
- retry once
- log downgrade cases

## 18. Future Refactoring Paths

Likely future refactors:

- replace JSON history with SQLite if state grows
- introduce app-specific metadata adapters
- add event-driven window cache invalidation
- split platform integrations into separate packages if platform support expands
