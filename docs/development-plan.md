# Window Switcher Development Plan

## 1. Purpose

This document breaks MVP development into concrete tasks and groups them into milestones.

It is intended for execution tracking, not product behavior definition.

## 2. Milestones

## Milestone 1: Foundation And System Capability

Goal:

- prove the app can open, inspect windows, and activate a chosen window on macOS

Tasks:

- set up the macOS app target, project structure, and baseline logging
- implement `PermissionService` for Accessibility status and prompt flow
- implement `GlobalHotkeyService`
- implement `ScreenService`
- implement `AXWindowDiscoveryService` to enumerate candidate windows
- implement initial `WindowMetadataResolver` with title normalization and screen assignment
- implement `AXWindowActivationService` for normal window activation
- add minimized-window restoration support
- build a minimal overlay panel that can show a static list of discovered windows
- manually validate normal and minimized activation on single and multiple displays

Exit criteria:

- global shortcut opens overlay
- current windows can be listed
- selecting a listed window can activate it
- minimized windows can be restored and activated

## Milestone 2: Search And Interaction

Goal:

- make the overlay usable as a keyboard-first search interface

Tasks:

- define domain models for query, window record, result item, and activation result
- implement `QueryParser` for `/win`, terms, `app:`, `title:`, and `screen:`
- implement `SearchScorer`
- implement `SearchEngine` filtering and ranking
- implement `SearchUseCase`
- implement `OverlayViewModel`
- build the overlay SwiftUI view with query input and result list
- add keyboard navigation for selection, confirm, and dismiss
- wire real-time filtering from input changes
- add empty-state and invalid-query presentation
- unit test parsing, filtering, and scoring

Exit criteria:

- `/win` queries return sensible results
- keyboard-only flow works end to end
- ranking is stable and explainable

## Milestone 3: History, Reliability, And UX Hardening

Goal:

- improve result quality and make failure modes safe and debuggable

Tasks:

- implement `UsageHistoryStore` with JSON persistence
- integrate history bonuses into ranking
- add query preference recording on successful activation
- add activation verification and one-time retry policy
- add stale-target handling when a window disappears after search
- add permission-missing instructional state in overlay
- improve error messaging for activation failures
- add structured diagnostic logs for discovery, search, and activation
- add integration tests around overlay state and activation orchestration
- run manual validation across the MVP scenario matrix

Exit criteria:

- recent usage improves ranking
- activation failures are surfaced clearly
- stale or inconsistent window state does not break the session

## Milestone 4: MVP Stabilization

Goal:

- prepare the MVP for regular use and future iteration

Tasks:

- tune performance of discovery and search paths
- review and tighten discovery filtering rules
- review result presentation for long titles and multi-display labeling
- document known unsupported app behaviors
- clean up internal APIs based on lessons from earlier milestones
- update `docs/product.md` and `docs/technical-design.md` to reflect shipped behavior

Exit criteria:

- core flows feel responsive
- known limitations are explicit
- documentation matches implemented behavior

## 3. Task Dependency Notes

- `PermissionService` and `GlobalHotkeyService` should land before overlay flow is finalized.
- `AXWindowDiscoveryService` and `AXWindowActivationService` are the critical path for MVP risk reduction.
- `SearchEngine` should be built on top of normalized `WindowRecord`, not raw platform data.
- `UsageHistoryStore` should not block Milestone 2 search usability.

## 4. Recommended Execution Order

If work is done sequentially, use this order:

1. app skeleton and logging
2. permission handling
3. hotkey and overlay shell
4. discovery
5. activation
6. metadata normalization
7. query parsing
8. search and ranking
9. keyboard interaction
10. persistence and history
11. reliability improvements
12. stabilization

## 5. Suggested Deliverables Per Milestone

### Milestone 1

- runnable app shell
- permission flow
- raw window discovery
- basic activation demo

### Milestone 2

- working searchable overlay
- ranked search results
- keyboard-first interaction loop

### Milestone 3

- persisted history
- verified activation flow
- clear failure handling

### Milestone 4

- polished MVP
- aligned documentation
- known-limitation list

## 6. Definition Of Done For MVP

MVP is complete when all of the following are true:

- the user can open the overlay from a global shortcut
- the user can search standard and minimized windows with `/win`
- the user can switch to the intended target window with keyboard only
- multi-display activation works in normal use
- recent usage influences ranking
- missing permission and stale-target cases are handled clearly
- product and technical docs match actual behavior
