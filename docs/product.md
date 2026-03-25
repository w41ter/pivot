# Window Switcher Product Document

## 1. Purpose

This document is the long-lived product specification for the macOS window switcher.

It is used to:

- define intended software behavior
- capture product constraints and non-goals
- resolve product-level ambiguity during development
- serve as the reference for future iteration

This document should be updated when product behavior changes in a meaningful way.

## 2. Product Definition

The product is a global window search and activation tool for macOS.

When the user presses a configured global shortcut, the app shows a search overlay on the current active screen. The user enters a structured query, sees matching windows, and presses `Enter` to switch focus to the target window.

The product is optimized for developer workflows where many windows from the same applications are open at once.

## 3. Primary Goal

Replace inefficient window switching flows such as `Cmd-Tab`, Mission Control, and manual mouse selection with a fast keyboard-driven flow:

`global shortcut -> query -> choose window -> focus target window`

## 4. Product Scope

### In Scope

- global shortcut to open and close the overlay
- search for standard macOS windows
- search for minimized windows
- real-time filtering while typing
- keyboard-only selection and activation
- window activation on multi-display setups
- lightweight structured query syntax
- ranking informed by recent usage

### Out of Scope

- browser tab search
- file search
- command launcher behavior
- cross-platform support in MVP
- guaranteed working directory extraction for all applications
- plugin system
- advanced query language with boolean operators

## 5. Core User Experience

### 5.1 Invocation

The user presses a configured global shortcut such as `Option+Space`.

The app opens a floating search UI centered on the currently active display.

### 5.2 Search

The user enters a query such as:

```text
/win vscode
/win vscode cloud
/win app:vscode title:cloud
```

The app shows matching windows in a ranked list.

### 5.3 Selection

The user navigates results with the keyboard:

- `Up` / `Down` changes the highlighted result
- `Enter` activates the highlighted result
- `Esc` closes the overlay

### 5.4 Activation

When the user confirms a result:

1. If the window is minimized, restore it.
2. Activate the owning application.
3. Raise the target window to the front.
4. Move effective keyboard focus to the target window.
5. Ensure the active focus ends up on the display containing the target window.

## 6. Supported Object Model

### 6.1 Window

For MVP, a searchable window is:

- a standard macOS application window
- a minimized application window

Excluded from MVP unless later specified:

- menu bar items
- transient panels not intended for user switching
- browser tabs as first-class entities

### 6.2 Working Directory

`workingDir` is an optional metadata field.

Constraints:

- it is not required for core functionality
- it may be unavailable for many applications on macOS
- the system must remain correct when this field is absent

If available in future iterations, it is used as an additional display and search field only.

## 7. Product Constraints

### 7.1 Platform

MVP targets macOS only.

### 7.2 Permissions

The product requires Accessibility permission to inspect and focus windows reliably.

Without Accessibility permission:

- search and activation must not pretend to work
- the UI should explain that permission is required

### 7.3 Multi-Display Behavior

This is a product-level requirement, not an implementation detail.

When a window on another display is selected:

- the chosen window must become frontmost
- keyboard focus must move into that window
- the resulting active context must be the target display's window, not just the app in general

The product must not rely on manually moving the mouse pointer to satisfy this behavior.

### 7.4 Minimized Windows

Minimized windows are part of the searchable set.

When selected:

- they must be restored before activation is considered complete

## 8. Query Language

### 8.1 MVP Command Set

Only one top-level command is supported in MVP:

```text
/win
```

### 8.2 Syntax

Supported forms:

```text
/win <term...>
/win app:<name>
/win title:<text>
/win screen:<name-or-index>
```

Examples:

```text
/win vscode
/win vscode cloud
/win app:vscode cloud
/win title:cloud
/win screen:2 vscode
```

### 8.3 Semantics

- unqualified terms match against `appName`, `title`, and `workingDir` when present
- `app:` filters by application name
- `title:` filters by window title
- `screen:` filters by screen name or index
- multiple terms are combined with logical AND
- multiple filters are combined with logical AND

### 8.4 Explicit Non-Goals For MVP

The following are intentionally unsupported in MVP:

- `OR`
- `NOT`
- grouping with parentheses
- regex
- fuzzy syntax beyond simple token parsing

## 9. Result Presentation

Each result should display, at minimum:

- app icon
- app name
- window title
- display identifier
- minimized status when applicable

Optional field:

- working directory

If a window has no visible title, the UI should display:

```text
(Untitled Window)
```

## 10. Ranking Principles

Search is not only filtering. Results must also be ranked.

Signals that should influence ranking:

- title match quality
- app name match quality
- working directory match quality when available
- recent successful usage
- preference for current-screen context when appropriate
- slight preference for non-minimized windows over minimized windows

The ranking model should remain explainable and deterministic enough to debug.

## 11. Functional Requirements

### 11.1 Overlay

- the overlay opens from a global shortcut
- the overlay can be dismissed with `Esc`
- invoking the shortcut again may close the overlay
- the overlay appears on the current active display

### 11.2 Search Lifecycle

- when the overlay opens, the app loads a current window snapshot
- filtering happens in memory while the overlay is open
- typing updates the result list in real time
- the first result is highlighted by default

### 11.3 Activation Lifecycle

On result confirmation, the system must:

1. verify the target still exists
2. restore it if minimized
3. activate the owning application
4. raise the target window
5. verify focus success

If activation fails, the system may retry a small number of times before reporting failure.

### 11.4 History

The product stores recent successful activations to improve ordering.

History is a ranking input, not a source of truth for window existence.

## 12. Non-Functional Requirements

### 12.1 Performance Targets

- overlay open latency: under 100ms target
- initial window snapshot: under 300ms target
- incremental filter update: under 16ms target, under 50ms acceptable for MVP
- activation should feel effectively immediate to the user

### 12.2 Reliability

- failure in one app should not break the overall tool
- missing metadata must degrade gracefully
- stale search results must be handled safely at activation time

### 12.3 Maintainability

The codebase should preserve a clean separation between:

- UI and interaction flow
- query parsing
- window discovery
- ranking
- activation
- persistence

This separation is important because product behavior will continue evolving.

## 13. Behavioral Rules

These rules should remain true unless this document is explicitly changed.

### 13.1 Search Rules

- `/win` is the only supported command in MVP
- unknown advanced syntax should not silently change semantics
- absence of `workingDir` must never remove a valid result unless the query explicitly requires it in a future version

### 13.2 Focus Rules

- success means the target window is frontmost and usable
- app activation alone is not sufficient if the wrong window remains focused
- restoring a minimized window is part of successful activation, not a separate best-effort action

### 13.3 UI Rules

- keyboard-only usage is a first-class requirement
- the overlay should remain visually simple and fast
- no product behavior should depend on pointer interaction

## 14. Product Decision Rules

This document is intended to answer product questions that arise during development.

When implementation details are unclear, use these rules:

1. Prefer the behavior that preserves the user-visible contract in this document.
2. Prefer correctness of window focus over extra metadata richness.
3. Prefer predictable query semantics over clever parsing.
4. Prefer graceful omission of optional metadata over inferred but misleading data.
5. Prefer keyboard-first behavior over pointer-assisted behavior.

If a development question cannot be answered from these rules, the product document should be updated before the behavior becomes implicit in code.

## 15. Error Handling Guidance

Expected failure modes:

- Accessibility permission missing
- target window disappeared between search and activation
- activation did not yield the intended focused window
- metadata such as title or working directory unavailable

Required handling principles:

- fail clearly
- fail locally
- do not corrupt future searches
- do not freeze the UI

## 16. Future Extension Points

Later product expansion may include:

- app-specific metadata adapters
- working directory extraction for selected applications
- additional top-level commands
- browser tab support
- more advanced ranking rules

These are future extensions, not MVP commitments.

## 17. Development Usage

Use this document as the source of truth for:

- what user-visible behavior is required
- which constraints are mandatory
- which items are optional or explicitly out of scope

Do not use this document as a technical design spec.

When development runs into ambiguity:

1. preserve the product constraints first
2. preserve user-visible correctness second
3. defer optional metadata or polish third

Technical architecture, module boundaries, interfaces, and implementation choices should live in separate engineering documents.

## 18. Change Management

This document is expected to evolve.

Whenever product behavior changes, update the relevant sections rather than appending ad hoc notes elsewhere.

Preferred update pattern:

1. adjust scope or behavior definition
2. update constraints if they changed
3. add or refine product decision rules if ambiguity was discovered
4. keep MVP and future-extension boundaries explicit
