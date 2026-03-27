# Window Switcher Product Document

## 1. Purpose

This document defines the user-facing product behavior of the macOS window switcher.

It is the long-lived reference for:

- what the product is
- how the main user flows work
- which capabilities are supported
- which constraints and non-goals remain true

This document is intentionally product-focused. It should describe behavior, not implementation details.

## 2. Product Summary

Window Switcher is a keyboard-first macOS utility for finding and activating application windows.

The default product form is:

- the app runs in the background
- the user presses a global shortcut to summon a lightweight launcher
- the user types a query into a single input field
- the user selects a result from a dropdown list
- the target window is activated and the launcher disappears

The product is optimized for users who frequently switch among many open windows, including multiple windows from the same application.

## 3. Product Modes

The product has three user-visible modes and one developer-facing mode.

### 3.1 Background Launcher Mode

This is the default mode for normal use.

Behavior:

- the app starts without presenting the main search window
- it remains available in the background
- the launcher appears only when summoned by the configured global shortcut

### 3.2 Settings Mode

The product includes a dedicated settings window for configuration and status.

The settings window is used to:

- change the global shortcut
- inspect required permissions
- trigger permission requests when needed
- understand current product status
- inspect shortcut registration health

Settings entry points:

- a Settings action in the menu bar item
- `/settings` from the launcher
- the standard macOS Settings scene for direct access

### 3.3 Runtime Mode

The product includes a dedicated runtime configuration window for user-authored automation scripts.

The runtime window is used to:

- enable or disable the automation runtime
- choose the JavaScript file to load
- inspect runtime load status
- inspect script registration status and errors
- review the hotkeys currently registered by the script
- reload the runtime after script edits when needed

Runtime entry points:

- `/runtime` from the launcher
- a Runtime section within the settings surface when practical

### 3.4 Debug Window Mode

The existing larger window-based UI may remain available for debugging and development workflows.

Rules:

- debug mode is not the default user experience
- debug mode is enabled only through a launch-time control intended for development use
- debug mode must not change the default background-launcher behavior for regular users

## 4. Primary User Experience

The primary flow is:

`global shortcut -> launcher appears -> type -> select result -> focus target window`

This flow must remain fast, keyboard-first, and predictable.

## 5. User Surfaces

## 5.1 Launcher

The launcher is the main interaction surface.

It should contain:

- one input field
- one dropdown result list below the input

It should not require additional panes, tabs, or persistent side content for the core window-switching flow.

Launcher rules:

- the launcher appears near the center of the active screen
- the launcher becomes ready for typing immediately
- the launcher hides when the interaction is finished or cancelled
- if there are no results, the dropdown list is hidden
- the launcher must distinguish between no-result state and unavailable state caused by missing permission

### 5.1.1 Result List

The result list is a dropdown attached to the input field.

Rules:

- the list shows matching window-search results
- the list is hidden when empty
- the list has a fixed visible height
- the list shows up to 5 items without scrolling
- if more than 5 results exist, the list becomes scrollable

The same dropdown surface may also show command suggestions when the current input indicates command discovery or command completion intent.

### 5.1.2 Launcher Dismissal

The launcher must disappear when:

- the user presses `Esc`
- the user confirms a result
- the app determines that the interaction should be cancelled

Pressing the global shortcut while the app is running in the background must wake the app and show the launcher.

Repeated use of the global shortcut is not required as a close mechanism in the default product flow. Dismissal is primarily handled through `Esc` and successful selection.

## 5.2 Settings Window

The settings window is the persistent configuration surface.

At minimum, it must provide:

- current shortcut display
- shortcut editing
- permission status display
- a clear action to request missing permission
- shortcut registration status
- clear feedback when the configured shortcut cannot be registered or conflicts with system behavior

If required permission is missing, the settings window should make that obvious without the user needing to guess why the product cannot work fully.

The settings window may include a developer-oriented area for debug-only controls, but those controls must remain clearly separated from normal end-user settings.

## 5.3 Runtime Window

The runtime window is the persistent configuration surface for scripting and automation.

At minimum, it must provide:

- runtime enabled or disabled state
- current runtime status
- script file path display and editing affordance
- a clear reload action
- a clear stop action
- visible script error reporting
- visible list of hotkeys registered by the current script

The runtime window should make it obvious whether the currently selected script is loaded successfully, failed to load, or is disabled.

The runtime window is not a general-purpose IDE. It is a configuration and diagnostics surface for a user-supplied script file.

## 5.4 Menu Bar Item

The product should expose a persistent menu bar item.

The menu bar item is used to:

- show that the app is running
- expose current product status at a glance
- provide a Settings entry
- provide a Runtime entry when automation support is enabled in the product
- provide basic utility actions such as quit when needed

Hovering over the menu bar item should help the user understand current status through standard macOS affordances such as tooltip text when practical.

The menu bar item should communicate at least these product states:

- ready
- accessibility permission missing
- shortcut registration unavailable or failed

## 6. Invocation And Lifecycle

### 6.1 Default Invocation

The default shortcut is `Option+Space`.

The shortcut must be configurable in settings.

### 6.2 Wake Behavior

When the user presses the configured shortcut:

- if the app is already running in the background, the launcher appears immediately
- if the launcher is already visible, repeated shortcut invocation does not need to dismiss it
- the interaction must begin on the currently active screen

### 6.3 Cancel Behavior

`Esc` is the universal cancel key for the launcher.

Expected result:

- the launcher disappears
- no window switch happens
- focus returns to the user's prior context naturally

## 7. Search Model

## 7.1 Search Scope

For the window-switching experience, searchable objects are:

- standard macOS application windows
- minimized application windows

Not part of this product scope:

- browser tabs as first-class items
- files
- command launching unrelated to window switching

## 7.2 Input Model

The launcher exposes a single input field.

Window search is the default behavior of this input field.

The product may also support command-like input forms such as `/win`, but the interface must still feel like one simple search box rather than a command console.

Supported behavior:

- typing updates results in real time
- the first selectable result is highlighted by default when results exist
- result filtering happens while the launcher is open
- when the user types `/`, the dropdown may switch to command suggestions such as `/win`, `/settings`, and `/runtime`
- command suggestions should include a short inline description of the action they perform

## 7.3 Query Semantics

The current top-level search capability is window search.

The product should support both of the following forms:

- plain input as the default window-search path
- `/win` as the explicit window-search command for compatibility and future expansion
- `/settings` as a command that opens the settings window
- `/runtime` as a command that opens the runtime configuration window

Command discovery behavior:

- typing `/` should surface available commands in the dropdown
- typing a partial command such as `/w` should filter command suggestions
- command suggestions should be selectable using the same highlighted-row model as normal results
- the highlighted command suggestion may be accepted through `Tab`
- accepting `/win` through completion should transform the input into `/win ` with a trailing space and ready cursor placement

Supported query intent includes:

- application name matching
- window title matching
- screen matching
- optional metadata matching when available

The product should favor forgiving matching over rigid exact syntax, as long as result ordering remains explainable.

## 7.4 Chinese And Pinyin Matching

Window search must support matching Chinese window or application names through pinyin-aware search.

Examples:

- a window titled `飞书` should be discoverable by typing `飞书`
- the same result should also be discoverable by typing `feishu`

Expected matching support:

- direct Hanzi matching
- full pinyin matching
- pinyin initial-letter matching
- common mixed-input matching when practical

Pinyin support is a search enhancement, not a separate mode. It should feel native to normal typing in the single input box.

Ranking guidance:

- exact or strong Hanzi matches should rank above transliterated matches when otherwise comparable
- full pinyin matches should rank above initial-letter-only matches when otherwise comparable

## 8. Keyboard Interaction

Keyboard control is a first-class product requirement.

Required behavior:

- `Up` moves selection upward through the list
- `Down` moves selection downward through the list
- `Tab` confirms command completion when the user is in command-discovery or command-completion context
- `Tab` otherwise moves selection forward through the result list by default
- `Enter` confirms the currently highlighted result
- `Esc` dismisses the launcher

Selection rules:

- keyboard navigation must work without pointer interaction
- the highlighted item must remain visible inside the scrollable list
- if no results exist, `Enter` must not trigger an undefined action
- `Tab` behavior must remain context-sensitive but predictable
- command completion via `Tab` must not unexpectedly activate a window

Interaction consistency rule:

- when the user is composing a top-level command such as `/w`, `Tab` should prefer command completion over result navigation
- once the command has been completed and the user is entering search terms such as `/win fei`, `Tab` should return to result-list navigation unless a future command-specific completion rule is explicitly defined

## 9. Result Presentation

Each result should display enough information for reliable disambiguation.

Required fields:

- app icon
- app name
- window title
- display identifier when relevant
- minimized state when relevant

If a window has no usable title, the UI should show a neutral fallback such as `(Untitled Window)`.

The launcher should remain visually compact and easy to scan.

## 10. Activation Behavior

When the user confirms a result, the product must try to make that window the active working context.

Required activation behavior:

1. verify the target still exists
2. restore it if minimized
3. activate the owning application
4. raise the target window
5. move effective keyboard focus to the target window

This must work across multiple displays in normal use.

Success means the chosen window becomes the usable frontmost target, not merely that the application becomes active.

## 11. Automation Runtime

The product supports an optional JavaScript runtime for advanced user automation.

The runtime exists to let users register global hotkeys and run bounded window-management actions from script callbacks.

The runtime is an advanced capability, not the primary interaction model. The default product experience remains launcher-first window switching.

### 11.1 Runtime Model

The runtime must support:

- one configured JavaScript entry file per user profile
- runtime enable and disable control
- runtime reload without requiring full app restart
- runtime status reporting
- script error reporting
- hotkey registration from JavaScript

The initial scripting surface should remain intentionally small and stable.

### 11.2 Supported Initial Script Actions

The first runtime release must support these user-visible actions:

- move the focused window to the display on the left
- move the focused window to the display on the right
- move the focused window to the display above
- move the focused window to the display below
- maximize the focused window within the current display's usable area
- restore the focused window from that maximized state
- toggle maximize and restore for the focused window

These actions should be callable from JavaScript callbacks registered to global hotkeys.

### 11.3 Directional Display Movement

Directional movement must follow the physical arrangement of displays rather than a fixed display index.

Rules:

- `left`, `right`, `up`, and `down` refer to the neighboring display in that geometric direction
- the product should choose the nearest display whose frame lies in the requested direction
- if no neighboring display exists in that direction, the action should do nothing and remain safe
- moving a window between displays should preserve size when practical
- moving a window between displays should preserve relative on-screen placement when practical
- the moved window must end fully inside the target display's usable area

This behavior should feel similar to directional monitor movement in tiling or desktop-shell environments.

### 11.4 Maximize And Restore Semantics

The initial maximize behavior is a window-layout action, not macOS full screen.

Rules:

- maximize should resize the window to fill the current display's usable area
- restore should return the window to the last non-maximized frame recorded by the product
- toggle maximize should maximize when the window is not currently maximized by this product and restore when it is
- the product should not require app-specific support for native zoom semantics in the initial release

### 11.5 Runtime Safety And Scope

The runtime should expose only a bounded host API in the initial release.

Non-goals for the first runtime release:

- arbitrary plugin installation flows
- package-manager integration
- unrestricted system automation beyond the host APIs
- a broad window-query language inside JavaScript
- cross-process scripting compatibility promises beyond documented host APIs

## 12. Permissions

The product depends on macOS permissions to inspect and activate windows reliably.

At minimum, the product must expose current permission status clearly.

The only required permission in the current product phase is Accessibility permission.

Permission rules:

- settings must show whether the required permission is granted
- when permission is missing, the UI must show a clear `Request Permission` action
- the product must not pretend window search or activation is fully available when permission is missing
- the automation runtime must obey the same permission constraints as the core window-management features

Launcher state guidance:

- when permission is missing, the launcher should show a dedicated unavailable state rather than an ordinary empty-result state
- the unavailable state should explain what is missing and point the user toward settings or permission request flow

If permission is unavailable, the product should fail clearly and locally rather than behaving inconsistently.

## 13. Product Principles

The following principles should guide product decisions:

1. background-first, summon-on-demand interaction is the default experience
2. keyboard-only use is a first-class requirement
3. the launcher should stay simple: one input, one result list
4. correctness of activation matters more than decorative UI
5. search behavior should be forgiving, but not mysterious
6. settings should make system requirements visible and actionable
7. debug UI must not leak into the default user workflow
8. command discovery should be learnable from the launcher itself
9. different launcher states must be clearly distinguishable
10. advanced automation must remain powerful without making the default product feel like a scripting tool

## 14. Performance Expectations

Target experience:

- launcher appears quickly enough to feel immediate
- typing feels real-time
- result navigation feels continuous
- activation feels immediate in normal cases

The launcher should feel materially faster than using `Cmd-Tab` followed by manual visual search.

## 15. Constraints And Non-Goals

Current constraints:

- macOS only
- dependent on platform permission behavior
- some metadata may be unavailable or inconsistent across applications
- some applications may expose limited or inconsistent window movement or resize behavior through Accessibility APIs

Current non-goals:

- browser-tab switching
- file search
- general command palette behavior outside window switching
- cross-platform support in the current product phase
- advanced boolean query language
- a fully general automation platform in the first runtime release

## 16. Future Expansion

This product structure leaves room for future additions such as:

- more searchable object types
- more commands in the same launcher
- richer ranking based on usage history
- app-specific metadata enrichments
- additional documented runtime APIs once the initial bounded scripting surface proves reliable

Any future expansion must preserve the default compact launcher interaction unless this document is explicitly changed.

## 17. Change Management

When product behavior changes, update this document by changing the relevant sections directly.

Preferred update order:

1. update the user-facing behavior
2. update the capability or constraint
3. update product principles if a new decision rule is needed

This document should remain a functional product handbook, not a technical design record.
