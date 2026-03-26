# Window Switcher Technical Design

## 1. Purpose

This document describes the target engineering design for the current product definition in `docs/product.md`.

It exists to:

- translate product behavior into concrete runtime structure
- identify architecture changes required from the current MVP implementation
- define module boundaries and state ownership
- describe delivery risks and implementation sequencing

This document focuses on engineering decisions. User-facing behavior belongs in `docs/product.md`.

## 2. Current State Assessment

The current codebase already contains useful MVP foundations:

- Accessibility permission service
- global hotkey registration
- window discovery and activation services
- search parsing, filtering, and scoring
- an overlay view model
- a placeholder settings scene

The current architecture is not yet aligned with the revised product shape.

Current mismatches:

- the app still launches into a primary debug-style window through `RootView`
- the launcher UI is still a large placeholder overlay, not a compact summon-on-demand launcher
- the interaction model assumes only window results, not command suggestions
- settings are mostly placeholder text and not a first-class configuration surface
- hotkey configuration is not persistent or observable as product state
- menu bar presence and status signaling are not designed as primary surfaces
- the search stack has no pinyin-aware matching layer

Conclusion:

- the current architecture should be evolved, not replaced wholesale
- platform services and most domain search primitives can be retained
- application coordination, launcher UI state, settings persistence, and command handling need explicit redesign

## 3. Design Goals

The technical design should optimize for:

- background-first app behavior
- clear separation between launcher state, settings state, and platform state
- deterministic keyboard interaction
- debuggable permission and hotkey failures
- incremental delivery from current MVP code to the new product form

## 4. Required Architecture Adjustments

The following adjustments are required relative to the current codebase.

## 4.1 App Shell Adjustment

Required change:

- move from "main debug window plus optional overlay" to "background app with menu bar item, settings window, and optional debug window"

Implications:

- `WindowSwitcherApp` must stop presenting the debug UI as the default app experience
- the debug window should be gated behind launch configuration or a developer-only scene
- app startup must initialize services without depending on a visible root window

## 4.2 Coordination Adjustment

Required change:

- split current single `AppCoordinator` responsibilities into clearer session and surface coordination roles

Reason:

- the same coordinator currently owns app startup, overlay lifecycle, permission refresh, discovery refresh, and activation
- the revised product needs additional state transitions for menu bar, settings, command routing, and launcher availability

## 4.3 Launcher State Model Adjustment

Required change:

- replace the current "query + window results + permission state" overlay model with a richer launcher session model

New requirements include:

- command suggestion mode triggered by `/`
- command completion via `Tab`
- dedicated unavailable state when Accessibility permission is missing
- no-result state distinct from unavailable state
- compact dropdown behavior shared by command items and window items

## 4.4 Settings And Persistence Adjustment

Required change:

- add persisted user settings for shortcut configuration and developer-mode flags

Reason:

- the current settings scene is static
- the launcher hotkey must be editable and survive restarts
- settings must surface real-time hotkey registration health

## 4.5 Search Pipeline Adjustment

Required change:

- extend query interpretation and search indexing to support command discovery and pinyin-aware matching

Reason:

- the current `QueryParser` only models `/win`
- the product now supports `/settings` and plain-input search
- pinyin full-spell and initial-letter matching must influence ranking

## 4.6 Status Reporting Adjustment

Required change:

- expose app status as a first-class observable model shared by launcher, settings, and menu bar

Minimum statuses:

- ready
- accessibility permission missing
- hotkey registration unavailable or failed

## 5. Target System Overview

The target system remains a single macOS app, but its runtime surfaces become:

```text
Menu Bar Surface
Launcher Surface
Settings Surface
Optional Debug Surface
```

Internally the app should be organized into five layers:

```text
UI Layer
Application Layer
Domain Layer
Platform Layer
Persistence Layer
```

### 5.1 UI Layer

Responsible for:

- compact launcher rendering
- dropdown list rendering
- settings window rendering
- menu bar menu rendering
- optional debug window rendering

### 5.2 Application Layer

Responsible for:

- startup orchestration
- launcher session lifecycle
- command routing
- settings presentation
- coordination between menu bar, hotkey state, permission state, and launcher state

### 5.3 Domain Layer

Responsible for:

- query interpretation
- command suggestion modeling
- window search and ranking
- pinyin match scoring
- launcher selection semantics

### 5.4 Platform Layer

Responsible for:

- global hotkey registration
- Accessibility permission checks and request flow
- window discovery
- window activation
- screen resolution
- menu bar integration

### 5.5 Persistence Layer

Responsible for:

- settings storage
- usage history storage
- lightweight developer preferences

## 6. Proposed Runtime Architecture

## 6.1 Core Coordinators

The app should move to the following coordinator structure.

### 6.1.1 AppSessionCoordinator

Top-level runtime owner.

Responsibilities:

- boot services
- load persisted settings
- start hotkey registration
- expose shared app status
- wire menu bar, launcher, settings, and debug surfaces

### 6.1.2 LauncherCoordinator

Owns launcher lifecycle.

Responsibilities:

- wake app on hotkey
- show and dismiss launcher
- load or refresh current window snapshot
- route launcher commands
- coordinate launcher confirmation actions

### 6.1.3 SettingsCoordinator

Owns settings state.

Responsibilities:

- expose editable hotkey settings
- expose Accessibility status
- expose hotkey registration health
- trigger permission request flow
- open the same Settings scene whether invoked from menu bar, launcher command, or direct scene access
- surface developer-only settings when debug mode is enabled

### 6.1.4 StatusCoordinator

Owns derived shared status.

Responsibilities:

- combine permission state and hotkey state
- provide status model to menu bar, launcher, and settings

## 6.2 Surface Controllers

### 6.2.1 LauncherWindowController

Replacement for the current placeholder overlay presentation path.

Responsibilities:

- show compact launcher panel on active screen
- keep the input focused
- dismiss on `Esc` or successful completion
- constrain dropdown height and placement

### 6.2.2 MenuBarController

Responsibilities:

- create the status bar item
- update icon/tooltip/menu based on shared app status
- open settings
- expose developer utilities when appropriate

### 6.2.3 DebugWindowController

Responsibilities:

- host the existing larger debug-oriented UI
- stay disabled by default
- reflect live state for diagnostics

## 7. Launcher State Design

## 7.1 Launcher Session Model

The current `OverlayViewState` is too narrow for the revised product.

It should evolve into a session state that can represent:

- hidden
- loading
- permission unavailable
- command suggestions
- window results
- inline error or status messaging

Suggested shape:

```swift
struct LauncherState: Equatable {
    let isVisible: Bool
    let inputText: String
    let mode: LauncherMode
    let items: [LauncherListItem]
    let selectedIndex: Int?
    let appStatus: AppStatus
    let message: LauncherMessage?
    let isLoading: Bool
}

enum LauncherMode: Equatable {
    case hidden
    case unavailable
    case commandSuggestions
    case windowResults
}

enum LauncherListItem: Equatable, Identifiable {
    case command(CommandSuggestion)
    case window(WindowSearchResult)
}
```

## 7.2 Launcher Input Interpretation

Input rules:

- empty input defaults to window search
- plain input searches windows
- `/` enters command discovery mode
- partial commands such as `/w` filter command suggestions
- completed `/win ` returns to window-search mode using the remaining input
- `/settings` is an action command, not a search command

## 7.3 Keyboard Rules

The launcher state machine must support:

- `Up` and `Down` selection movement
- `Esc` dismissal
- `Enter` confirm highlighted item
- `Tab` command completion when in command composition context
- `Tab` result navigation when in result navigation context

Key requirement:

- `Tab` must never activate a window directly

## 8. Command Design

## 8.1 Supported Commands

Current command set:

- `/win`
- `/settings`

## 8.2 Command Suggestion Model

Suggested shape:

```swift
struct CommandSuggestion: Equatable, Identifiable {
    let id: String
    let command: String
    let summary: String
    let action: LauncherCommandAction
}

enum LauncherCommandAction: Equatable {
    case completeInput(replacement: String)
    case openSettings
}
```

`/win` should usually complete the input to `/win `.

`/settings` may either complete or trigger open immediately, but the implementation should preserve one stable behavior. Current product preference is:

- `Tab` completes
- `Enter` executes

## 9. Search And Matching Design

## 9.1 Query Parsing

The parser should support:

- bare input as default window search
- explicit `/win`
- explicit `/settings`
- stable rejection of unknown commands

Suggested command model:

```swift
enum QueryCommand: Equatable {
    case win
    case settings
    case unknown(String)
}
```

Unknown commands should not be treated as window terms silently when the input begins with `/`.

## 9.2 Searchable Text Index

Window records should gain normalized search fields rather than recomputing every comparison ad hoc.

Suggested addition:

```swift
struct WindowSearchIndex: Hashable {
    let appName: String
    let title: String
    let screenName: String
    let workingDir: String?
    let pinyinTokens: [String]
    let pinyinInitials: [String]
}
```

The index can be built during metadata resolution or in a dedicated search-index builder.

## 9.3 Pinyin Matching

Required support:

- Hanzi exact and substring matching
- full pinyin matching
- pinyin initial-letter matching

Scoring guidance:

- direct Hanzi match should rank above transliterated match
- full pinyin match should rank above initials-only match
- initials-only match should still be eligible, but weaker

Implementation guidance:

- keep pinyin conversion isolated behind a protocol
- avoid tying the search engine directly to a specific conversion library

Suggested protocol:

```swift
protocol TextPhoneticEncoding {
    func makeIndexTokens(for text: String) -> PhoneticIndex
}

struct PhoneticIndex: Equatable {
    let fullTokens: [String]
    let initials: [String]
}
```

## 10. Settings And Status Design

## 10.1 Settings Model

Suggested shape:

```swift
struct UserSettings: Codable, Equatable {
    var launcherHotkey: HotkeyDescriptor
    var showDebugWindowOnLaunch: Bool
}
```

## 10.2 Hotkey Registration State

The hotkey subsystem should expose more than a static configured value.

Suggested state:

```swift
enum HotkeyRegistrationStatus: Equatable {
    case registered(HotkeyDescriptor)
    case unavailable(HotkeyDescriptor, reason: String)
}
```

This state should flow into:

- settings UI
- menu bar status
- startup diagnostics

## 10.3 Shared App Status

Suggested shape:

```swift
enum AppStatus: Equatable {
    case ready
    case accessibilityPermissionMissing
    case hotkeyUnavailable(reason: String)
}
```

## 11. Permission Design

Accessibility remains the only required permission in the current product phase.

Launcher behavior when permission is missing:

- do not show ordinary window results
- show an unavailable state with guidance
- still allow settings access

Settings behavior:

- show current Accessibility status
- show `Request Permission`
- allow user to re-check status after system interaction

## 12. Persistence Design

Two persisted stores are required.

## 12.1 Settings Store

Stores:

- configured hotkey
- debug visibility preference

Recommendation:

- JSON or `UserDefaults` is acceptable for initial delivery
- keep the store abstracted behind a protocol so migration remains easy

## 12.2 Usage History Store

The existing history concept remains valid.

Additional note:

- history should remain separate from settings storage

## 13. Proposed Code Organization

The current `WindowSwitcher/` directory structure can be preserved with additions and some responsibility shifts.

Suggested structure:

```text
WindowSwitcher/
  App/
    WindowSwitcherApp.swift
    AppSessionCoordinator.swift
    SettingsView.swift

  Application/
    Coordination/
      AppSessionCoordinator.swift
      LauncherCoordinator.swift
      SettingsCoordinator.swift
      StatusCoordinator.swift
      WindowMetadataResolver.swift
    Launcher/
      LauncherViewModel.swift
      LauncherState.swift
      LauncherCommandRouter.swift
      LauncherItemBuilder.swift
    Search/
      SearchUseCase.swift
      CommandSuggestionProvider.swift
    Settings/
      SettingsViewModel.swift

  Domain/
    Models/
      WindowRecord.swift
      WindowQuery.swift
      WindowSearchResult.swift
      CommandSuggestion.swift
      UserSettings.swift
      AppStatus.swift
      HotkeyRegistrationStatus.swift
    Search/
      SearchEngine.swift
      SearchScorer.swift
      QueryParser.swift
      PinyinSearchEncoder.swift

  Platform/
    Accessibility/
      AccessibilityPermissionService.swift
      AXWindowDiscoveryService.swift
      AXWindowActivationService.swift
    Hotkey/
      GlobalHotkeyService.swift
    MenuBar/
      MenuBarController.swift
    Screens/
      ScreenService.swift
    Persistence/
      SettingsStore.swift
      UsageHistoryStore.swift

  UI/
    Launcher/
      LauncherView.swift
      LauncherDropdownView.swift
      LauncherRowView.swift
    Settings/
      SettingsView.swift
    Debug/
      RootDebugView.swift
```

## 14. Required Implementation Tasks

These tasks represent architecture work implied by the new product shape.

### 14.1 App Shell Migration

- convert the app to background-first startup behavior
- keep the debug window behind launch configuration
- add menu bar scene/controller as a primary surface

### 14.2 Coordinator Refactor

- split `AppCoordinator` into smaller coordinators or view models by responsibility
- extract shared app status derivation
- separate launcher lifecycle from settings lifecycle

### 14.3 Launcher Rewrite

- replace `PlaceholderOverlayView` with a compact launcher
- add dropdown list that supports both command items and window items
- implement dedicated unavailable state and no-result state

### 14.4 Command System

- extend query parsing for `/settings`
- add command suggestion provider
- add command completion and routing

### 14.5 Search Enhancement

- add pinyin indexing
- add initials matching with lower ranking
- update scoring to combine Hanzi, pinyin, initials, history, and minimized state

### 14.6 Settings Implementation

- persist user-configured hotkey
- display Accessibility state
- display hotkey registration state
- add permission request action

### 14.7 Hotkey Health

- teach the hotkey service to surface registration failures
- trigger re-registration when settings change
- propagate health changes into settings and menu bar

### 14.8 Status Surface Implementation

- add menu bar icon state changes
- add menu actions for settings and quit
- add tooltip or equivalent lightweight status hint

## 15. Testing Strategy

## 15.1 Unit Tests

Add or expand coverage for:

- command parsing
- command suggestion filtering
- launcher state transitions
- pinyin ranking rules
- initials ranking below full pinyin
- app status derivation
- hotkey settings persistence

## 15.2 Integration Tests

Add or expand coverage for:

- launcher invocation flow
- command completion flow
- `/settings` routing
- unavailable launcher state when permission is missing
- hotkey re-registration after settings update

## 15.3 Manual Validation Matrix

Must manually validate:

- background launch with no debug window
- menu bar visibility and status
- launcher wake from hotkey
- `Esc` dismissal
- `/` command suggestions
- `/win` tab completion
- `/settings` execution
- Chinese direct matching
- full pinyin matching
- initials matching
- Accessibility missing flow
- shortcut reconfiguration flow

## 16. Technical Risks

### 16.1 Menu Bar And Background App Behavior

Risk:

- macOS app lifecycle behavior can become awkward when mixing settings, launcher panel, and optional debug window

Mitigation:

- keep one app-session coordinator as the single source of truth
- keep debug mode isolated

### 16.2 Hotkey Registration Failure Visibility

Risk:

- registration may fail silently or conflict with system-level shortcuts

Mitigation:

- make registration status explicit
- expose failure in settings and menu bar

### 16.3 Pinyin Search Quality

Risk:

- poor transliteration or tokenization can make results feel random

Mitigation:

- keep scoring explicit
- test with a representative Chinese app/title set
- separate phonetic encoding from scoring

### 16.4 State Explosion In Launcher

Risk:

- command suggestions, unavailable state, loading state, and result state can become tangled in one view model

Mitigation:

- model launcher state explicitly
- keep command routing separate from search logic

## 17. Migration Guidance

Recommended migration order:

1. introduce shared settings and app-status models
2. add menu bar and background-first app shell
3. refactor coordinator boundaries
4. replace placeholder overlay with compact launcher state and UI
5. add command discovery and `/settings`
6. add configurable hotkey and health feedback
7. add pinyin search enhancements
8. harden tests and diagnostics

This order preserves existing window discovery and activation work while moving the app toward the revised product model.
