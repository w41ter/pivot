# Window Switcher Development Plan

## 1. Purpose

This document turns the revised product definition and technical design into executable development work.

It is used to:

- identify unsupported or partially supported functionality
- call out required architecture changes
- decompose the work into milestones
- define milestone exit criteria

This document is for delivery planning, not product behavior definition.

## 2. Current Delivery Status

Already present in the codebase:

- Accessibility permission service
- global hotkey registration with default shortcut
- window discovery
- window activation
- plain search parsing and ranking
- placeholder overlay interaction
- placeholder settings window

Not yet aligned with the current product definition:

- background-first app shell
- menu bar item as a primary surface
- compact launcher UI
- command suggestion and command completion flow
- `/settings` command routing
- configurable and persisted shortcut
- hotkey registration health feedback
- dedicated unavailable state for missing permission
- pinyin full-spell matching
- pinyin initials matching
- menu bar status indication
- debug mode isolation behind launch configuration

## 3. Required Architecture Work

These are not optional polish items. They are required to support the revised product.

### 3.1 App Shell Refactor

- stop launching into the debug window by default
- make the app background-first
- add menu bar ownership to the app shell
- keep the debug window available only behind a developer-oriented launch control

### 3.2 Coordinator Refactor

- split `AppCoordinator` responsibilities
- introduce shared app status derivation
- separate launcher flow from settings flow

### 3.3 Launcher State Refactor

- replace the current overlay state model with a launcher session model
- support command suggestions, unavailable state, and window result state
- preserve keyboard-first selection and dismissal behavior

### 3.4 Search Pipeline Refactor

- extend query parsing for `/settings`
- support command suggestions from `/`
- add pinyin indexing and scoring

### 3.5 Settings And Persistence Refactor

- add a persisted settings store
- persist launcher shortcut
- expose registration and permission state in settings

## 4. Functional Gaps To Close

The following user-facing capabilities remain unsupported or incomplete.

## 4.1 Launcher Behavior

- wake and show compact launcher while app runs in background
- dismiss launcher with `Esc`
- remove dependency on the large debug-style root window
- show only one input field and one dropdown list
- limit visible dropdown rows to 5 and scroll beyond that

## 4.2 Command Interaction

- show `/win` and `/settings` suggestions when input starts with `/`
- filter command suggestions on partial command input
- support `Tab` command completion
- support `/settings` execution from launcher

## 4.3 Result Interaction

- unify command-row and window-row selection behavior
- preserve `Up` and `Down` navigation
- use `Tab` for result navigation outside command-completion context
- use `Enter` to confirm highlighted item

## 4.4 Settings

- real settings window instead of placeholder text
- editable shortcut
- visible Accessibility permission state
- visible hotkey registration state
- `Request Permission` action

## 4.5 Status Surfaces

- persistent menu bar icon
- menu bar status reflection
- menu bar Settings entry
- menu bar quit action

## 4.6 Search Quality

- Chinese direct matching
- full pinyin matching
- initials matching with lower ranking than full pinyin
- preserved ranking quality across normal English search

## 4.7 Error And State Clarity

- distinguish no-result state from missing-permission state
- surface hotkey registration failures
- keep settings reachable even when window search is unavailable

## 5. Milestones

## Milestone 1: App Shell And Status Foundation

Goal:

- convert the app into the correct product shell before deeper UI and search work

Tasks:

- add an app-session level coordinator
- make the app run background-first
- stop showing the debug window by default
- add menu bar item infrastructure
- define shared app status model
- surface Accessibility status in shared state
- surface hotkey registration status in shared state
- keep existing debug window available behind launch configuration

Exit criteria:

- app can launch without showing the debug window
- menu bar item is visible
- app status can represent ready, permission missing, and hotkey unavailable
- debug window remains available only in developer-oriented flow

## Milestone 2: Compact Launcher Rewrite

Goal:

- replace the placeholder overlay with the real launcher interaction model

Tasks:

- replace `PlaceholderOverlayView` with compact launcher UI
- show one input field and one dropdown
- cap visible results at 5 rows with scrolling
- implement launcher dismissal through `Esc`
- keep input focused when launcher appears
- add distinct no-result state
- add distinct permission-unavailable state
- ensure launcher still opens on the active screen

Exit criteria:

- hotkey summons compact launcher
- launcher hides on `Esc`
- launcher displays results in the compact dropdown pattern
- no-result and unavailable states are visually and behaviorally distinct

## Milestone 3: Command Discovery And Routing

Goal:

- make the launcher self-discoverable and support settings routing

Tasks:

- extend query parsing for `/settings`
- add command suggestion provider
- show `/win` and `/settings` suggestions after `/`
- support partial command filtering such as `/w`
- support `Tab` command completion to `/win `
- support `Enter` execution for `/settings`
- route launcher command actions without confusing them with window activation
- add inline command descriptions in dropdown rows

Exit criteria:

- typing `/` shows command suggestions
- typing `/w` highlights `/win`
- `Tab` completes `/win `
- `/settings` can be triggered from the launcher
- command suggestions and window results share predictable navigation

## Milestone 4: Settings And Hotkey Configuration

Goal:

- make configuration real and persistent

Tasks:

- introduce a settings store
- persist configured hotkey
- allow shortcut editing in settings
- trigger hotkey re-registration after shortcut change
- surface registration success or failure in settings
- surface Accessibility permission state in settings
- add `Request Permission` action
- keep `/settings` opening the same settings surface

Exit criteria:

- user can change shortcut in settings
- changed shortcut persists across relaunch
- settings shows current Accessibility state
- settings shows hotkey registration state
- invalid or unavailable shortcut registration is visible to the user

## Milestone 5: Pinyin Search Enhancement

Goal:

- make Chinese app and window names discoverable through transliterated input

Tasks:

- add phonetic encoding abstraction
- build pinyin index data for searchable fields
- support Hanzi search and full pinyin search together
- support initials matching
- update scorer to rank Hanzi above full pinyin and full pinyin above initials
- add representative unit tests for Chinese and mixed-input cases

Exit criteria:

- `飞书` can be found with `飞书`
- `飞书` can be found with `feishu`
- initials like `fs` can match when applicable
- initials-only matches rank below stronger direct and full-pinyin matches

## Milestone 6: Status Hardening And Release Readiness

Goal:

- make the product understandable and reliable in day-to-day use

Tasks:

- reflect shared app status through the menu bar item
- add tooltip or equivalent short status hint
- add menu actions for Settings and Quit
- improve logs around launcher invocation, command routing, and hotkey registration
- add integration tests for launcher state transitions
- validate permission-missing, hotkey-failure, and settings-routing flows
- review docs for shipped behavior alignment

Exit criteria:

- menu bar item reflects real runtime state
- launcher remains usable and understandable across expected failure modes
- settings stays reachable from both menu bar and launcher
- technical and development docs match shipped behavior

## 6. Task Breakdown By Area

This section lists the main work items in a more implementation-oriented grouping.

## 6.1 App Shell

- create `AppSessionCoordinator`
- move startup wiring out of root debug UI assumptions
- add menu bar controller
- gate debug window behind launch configuration

## 6.2 Launcher

- introduce `LauncherState`
- introduce `LauncherListItem`
- implement compact launcher view
- implement launcher dropdown row variants
- implement unavailable state messaging

## 6.3 Commands

- extend `QueryCommand`
- add `CommandSuggestion` model
- implement command suggestion provider
- add command router for `/settings`
- implement `Tab` completion semantics

## 6.4 Search

- add phonetic encoder abstraction
- enrich search index with pinyin forms
- update scorer
- expand search tests

## 6.5 Settings

- add `UserSettings`
- add settings store
- implement shortcut editor view model
- implement permission and registration status presentation

## 6.6 Hotkey

- expose registration outcome as state
- support runtime re-registration
- propagate status updates to settings and menu bar

## 6.7 Diagnostics And Testing

- add logs for command-mode transitions
- add logs for shortcut changes and registration failures
- add launcher state transition tests
- add command parsing and completion tests
- add pinyin scoring tests

## 7. Dependency Notes

- app-shell changes should land before the compact launcher rewrite is considered complete
- command completion design depends on the new launcher state model
- settings persistence should land before hotkey customization is exposed in UI
- pinyin scoring should be implemented after the search index abstraction exists
- menu bar status accuracy depends on shared app status derivation

## 8. Suggested Execution Order

1. shared status model and app-session coordinator
2. menu bar infrastructure and background-first app shell
3. launcher state refactor
4. compact launcher UI
5. command suggestion and `/settings` routing
6. settings persistence and shortcut editing
7. hotkey re-registration and status feedback
8. pinyin indexing and ranking
9. hardening, diagnostics, and full validation

## 9. Definition Of Done

The revised product can be considered complete when all of the following are true:

- the app defaults to background-first behavior
- a menu bar item is present and reflects runtime state
- the launcher is a compact one-input, one-dropdown experience
- `Esc` dismisses the launcher
- `/` reveals command suggestions
- `Tab` completes `/win ` during command composition
- `/settings` opens the settings window
- the shortcut is configurable and persisted
- settings clearly show Accessibility state and hotkey registration state
- Chinese names can be found by Hanzi, full pinyin, and initials
- initials rank below full pinyin matches
- debug UI exists only as a developer-facing mode
- docs reflect shipped behavior
