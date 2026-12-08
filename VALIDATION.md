# Release candidate 1.0.0 (6)

Prepared October 19, 2026 with Xcode 26.6 / iOS 26.5.

- iPhone 17 Pro Max: full 50-test rerun passed. The first run during concurrent
  simulator startup timed out in the CAS history test (both assertions in that
  test failed); the complete rerun passed with fewer simulators running.
- iPad Pro 13-inch (M5): full 50-test suite passed.
- Ten native-size App Store JPEG screenshots exported and visually inspected.
  The first iPad matrix capture preceded WebKit's composited frame; it was
  recaptured after adding a presentation delay to the UI test.
- Clean staged-source unsigned device archive passed dependency, privacy-manifest,
  icon, license, and pinned asset audits. Icon is opaque 1024 × 1024 RGB.
- Listing field lengths and screenshot sizes/alpha checks pass locally.

Evidence: `.build/Release-iPhone-final.xcresult`, `.build/Release-iPad.xcresult`,
`.build/Release-iPad-capture.xcresult`, and `.build/release-archive-final.log`.
The archive is `.build/clean-release/.build/Release/ClockworkCalc.xcarchive`.

No signed distribution archive, App Store Connect validation/upload, TestFlight
installation, physical-device testing, or public release is claimed. See
`Release/RELEASE-CHECKLIST.md` for the account, hosting, and owner-selection steps.
The source tree was unchanged in calculation behavior for this release preparation.

# Version 0.5 validation — engineering notation

Validated 2026-10-19 with Xcode 26.6 and the iOS 26.5 runtime.

- Full 48-test suites passed on iPhone 17 Pro and iPad Pro 11-inch (M5).
- After final formatting refinements, all 8 notation tests and the engineering
  UI test passed on both devices: 50 distinct tests covered across these runs.
- Clean-export unsigned arm64 device Release build and packaged dependency/license
  audit passed. No third-party dependencies changed.

Notation checks cover powers of three, zero, negative numbers, boundary scales,
very small/large values, preservation of decimal digits without Double conversion,
SI prefixes and fallback outside their range, scientific TeX conversion, identifier
and subscript preservation, expression precedence, complex values, units, CAS
matrices and symbolic coefficients, canonical result reuse, old history decoding,
notation recall, and migration of the old Exact/Decimal preference.

UI tests select both new options and inspect the formatted values. Exported
screenshots were visually checked, including the micro symbol and the longer
format menu label on iPhone. Copy/Ans/Use result intentionally retain canonical
numeric expressions rather than display-only SI symbols.

Evidence in ignored `.build/`:

- `Engineering-iPhone.xcresult` and `Engineering-iPad.xcresult`: full suites.
- `Engineering-iPhone-final.xcresult` and `Engineering-iPad-final.xcresult`:
  final notation and UI checks.
- `engineering-device.log` and `EngineeringDevice/Build/Products/Release-iphoneos/ClockworkCalc.app`.

Physical-device execution and App Store/TestFlight distribution remain untested.

## Previous version 0.4 validation — improper-integral analysis

Validated 2026-10-19 with Xcode 26.6 and the iOS 26.5 SDK/runtime.

| Check | Result |
| --- | --- |
| iPhone 17 Pro simulator | 41 tests passed: 14 CAS, 19 native engine/licensing, 3 model, 5 UI |
| iPad Pro 11-inch (M5) simulator | Same 41 tests passed |
| Offline CAS adapter checks under Node | 77 checks passed |
| Clean-export arm64 device Release build (unsigned) | Passed |
| Packaged-app dependency, license, and asset audit | Passed |

The CAS tests use the actual WebKit worker and packaged Nerdamer bundle plus the
original MIT improper-integral module. New checks cover exponential tails,
singular endpoints, separately convergent interior components, both infinite
bounds, reversed bounds, numeric results, divergence without principal-value
cancellation, and unsupported convergence analysis. Symbolic failures are
reported as unresolved rather than mistaken for divergence or convergence.

The adapter checks also cover logarithmic endpoints, polynomial-times-exponential
tails, absolute-value branches, removable holes preserved before simplification,
and a pole at an irrational quadratic root whose limit analysis remains unresolved.
The module deliberately avoids Nerdamer's general limit routine: exploratory
checks found incorrect answers for transformed square-root endpoint expressions.
It uses explicit elementary limit rules and verifies each primitive by differentiation.

Existing tests retain coverage of symbolic algebra, matrix operations, systems,
finite quadrature, input bounds, history, worker cancellation/deadline/recovery,
fraction typesetting, matrix entry, and landscape controls. The new UI test enters
an infinite-bound integral, checks the result, and opens its full calculation notes.
Screenshots verify the infinity symbol and readable result in dark mode.

Evidence stays in ignored `.build/` paths:

- `Improper-iPhone.xcresult` and `Improper-iPad.xcresult` — full suites.
- `Improper-iPhone-guard.xcresult` and `Improper-iPad-guard.xcresult` — CAS rechecks
  after wrapping unclassified symbolic failures as unresolved.
- `Improper-iPhone-UI.xcresult` and `Improper-iPad-UI.xcresult` — UI rechecks after
  making all calculation notes accessible by tapping the information label.
- `improper-device.log` and `ImproperDevice/Build/Products/Release-iphoneos/ClockworkCalc.app`.

Physical device execution and App Store/TestFlight deployment have not been
tested. The deployment target is iOS 17+, while runtime validation used 26.5.
These tests establish the listed cases, not general CAS correctness. Improper
integration supports a bounded elementary class; e.g. the Gaussian integral over
an infinite interval remains unresolved. Finite quadrature's samples are not a
universal continuity proof or error guarantee. General solving can be incomplete.

The device build used a clean export of staged source, excluding ignored legacy
libraries and prior build products. The payload audit verified exact pinned
Nerdamer/decimal.js/KaTeX assets and notices and found no legacy calculation
library linkage or datasets. No additional third-party dependency was introduced.

## Keypad update — 1.0.0 build 7 (2026-10-20)

Moved delete to the top-right keypad position and added a persistent EE button
beside the expression editor. Numeric EE entry retains scientific-notation
precedence (`1/2e3` evaluates to `1/2000`).

Targeted validation passed on iPhone 17 Pro Max and iPad Pro 13-inch (M5),
iOS 26.5: four model tests and two UI tests per device, zero failures.
Checks cover cursor/selection entry, positive and negative exponents, exact
results, delete placement and landscape control reachability. The iPhone
portrait screenshot was visually inspected. Results are in
`.build/Keypad-iPhone-final.xcresult` and `.build/Keypad-iPad.xcresult`.

The build 6 release archive and store screenshots predate this update and must
be regenerated before submission.

## Full-size EE key — build 8 (2026-10-20)

EE now occupies the bottom-row keypad position beside the decimal point,
replacing the comma key. Commas remain available through the text keyboard.
The editor accessory was removed. Targeted iPhone UI tests passed for EE
position and equal key width, positive/negative exponent evaluation, delete
placement and landscape reachability (two tests, zero failures).

## Regrouped keypad — build 9 (2026-10-20)

Scientific functions occupy the first two rows; AC and delete share the top
right. EE sits beside 9; division, multiplication and subtraction align down
the right edge. The conversion key displays Units and remains x in CAS mode.
Two targeted iPhone UI tests passed, covering placement, key width, exponent
evaluation, conversion accessibility label and landscape reachability.
The portrait screenshot was visually inspected. Results: `.build/Keypad9.xcresult`.

## Duo layout — build 12 (2026-10-23)

Built with Xcode 27.1 (27A9275) and the iOS 27.1 SDK. A persistent
NavigationSplitView preserves the calculator hierarchy across window changes.
The outer calculator does not scroll. Only the result panel and expression editor
scroll internally. Wide windows place the editor/results beside the complete
keypad; narrower windows stack them. Key targets remain at least 44 points tall.

On the iOS 27.1 Duo simulator, the unfolded 951 × 669-point window passed
`testWideKeypadFitsWithoutScrolling`: keypad keys were hittable, within the
window, and at least 44 points high. The inner-display screenshot was visually
inspected and is saved as `Release/duo/unfolded-keypad.png`. The folded layout
was also visually inspected. Two further UI tests passed with zero failures:
calculation state across rotation and EE entry/upper-right delete placement.
Logs: `.build/duo-fixed-test.log` and `.build/duo-fixed-regression.log`.

The signed build succeeded, and build 12 was installed and launched successfully
on the user's physical iPhone Duo running iOS 27.2. Physical display appearance
was not independently captured. A full-suite attempt was interrupted; only the
targeted checks above are claimed. App Store/TestFlight distribution remains
unvalidated. The packaged build 6 release archive must be regenerated.

## Integrated expression panel — build 13 (2026-10-23)

Removed the separate expression bar and its placeholder, retaining the editable
expression inside the result panel. Calculator/CAS now uses a menu in the system
toolbar, which appears at the side on the unfolded Duo. The signed device build
succeeded and was installed and launched on the physical Duo. The targeted
EE/delete UI regression passed on the Duo simulator, including selecting
Calculator from the new toolbar menu.

## Blank calculation start — build 14 (2026-10-23)

Removed the welcome/sample expression card. Launch loads history without showing
an unrelated previous result beside an empty editor. AC clears the displayed
result as well as the expression. Signed device build succeeded; the fraction
entry/result UI test passed on the Duo simulator. Installed and launched on the physical Duo; Device Hub confirmed the empty
calculator has no restored sample expression/result. Inspection revealed the
reported input `200/(1/2π150e−6*60)`. Fixed implicit multiplication before a
number following a symbol or group, while keeping separate bare numbers invalid.
All 20 EngineTests passed, including that exact input versus its explicit-product
equivalent. Starting a calculation clears the old result so errors are not shown
alongside an unrelated answer. Multiplication/division retain left-to-right
precedence; parentheses are required to group a denominator product.

## Unit converter — build 15 (2026-10-24)

Added a separate converter with 11 categories, From/To menus, unit swapping,
copyable live results, and a fixed keypad. Uses Apple Foundation Measurement
conversions without adding third-party libraries. Conversion tests passed for
feet/centimeters, Celsius/Fahrenheit, and round trips for every listed unit.
The Duo simulator UI test passed for entering converter mode, live conversion,
swapping units, clearing, and reaching EE. Signed device build succeeded.

## Compact unit converter — build 16 (2026-10-24)

Removed the converter ScrollView, condensed labels and actions into rows, and
reduced value text and padding. Long values scale to one line. Short landscape
windows use side-by-side controls and keypad. The Duo UI test passed with zero
scroll views and category/unit menus, swap/copy controls, and bottom keys inside
the window and hittable. Signed build succeeded and installed on the Duo.

## Single-line unit selectors — build 17 (2026-10-24)

Unit menus take the available row width, keep their text on one line, and scale
long labels down when necessary. The wide layout allocates more width to the
conversion panel. Signed device build succeeded.

## Programmer and Duo mode menu — build 18 (2026-10-27)

Five programmer unit tests passed, covering word widths, full UInt64 entry,
overflow, bitwise operations, signed division/shifts, invalid digits and recovery.
Duo and standard iPhone simulator programmer UI checks passed after correcting
base-selector hit regions. Converter regression passed. Signed device build
installed and launched. Device Hub inspection of build 19 confirms the mode
button appears immediately above History in the Duo side toolbar.

## Quick Calculator widget — build 19 (2026-10-27)

Signed app and widget extension build succeeded; installed and launched on the
physical Duo. Ten standalone Swift calculator checks passed: arithmetic,
decimals, division-by-zero recovery, deletion, fresh entry, operator replacement,
Codable continuation, and page cycling. Run with:

```sh
swiftc Widget/QuickCalculation.swift Tests/quick-widget-tests.swift -o /tmp/fraction-widget-tests
/tmp/fraction-widget-tests
```

Widget actions explicitly use IntentAuthenticationPolicy.alwaysAllowed and do
not open the app. Extension-local defaults isolate scratch calculations from
app history. Lock Screen layout, interaction, and genuinely locked-device
execution have not yet been verified; user setup/testing is pending. No security
settings were weakened.

## Widget removal — build 20 (2026-10-27)

Removed the experimental Quick Calculator extension, scratch engine, and its
standalone tests at user request. Programmer mode and Duo sidebar are retained.
Signed device build succeeded and installed on the physical Duo. Verified the
built app contains no PlugIns directory or embedded widget extension.

## History navigation and toolbar spacing — build 21 (2026-10-27)

Replaced the duplicate history NavigationSplitView sidebar with one calculator
NavigationStack. History is only presented as a sheet with Done, avoiding a
sidebar becoming the root screen when the Duo closes. Added a fixed toolbar
spacer between Mode and History on the Duo. The history dismissal UI regression
passed across portrait/landscape changes on the Duo simulator. Physical folding
while History is open still needs confirmation. Signed build succeeded, installed,
and launched on the Duo; Device Hub shows separate Mode/History buttons and the
full keypad on the outer display.

## Clockwork Calc — build 22 (2026-10-27)

Renamed app, project, scheme, module, bundle identifier, repository, and current
source/documentation references. Preserved third-party license bytes. Added
operator continuation from a completed result, Ans from persisted history,
PasteButton without keyboard focus, and four electrical Quick Calc worksheets.
ModelTests and QuickCalcTests passed on the Duo simulator, including chaining,
history restoration, known formula values, invalid inputs and overflow. UI test
passed for copy/clear/paste with no keyboard, reachable keypad, Quick Calc mode,
and the 6 W power example. Signed device build and distribution audit passed.
Installed and launched on the Duo and copied its existing history into the new
app container. Visually checked the name, paste control, and Quick Calc layout.
Previous release screenshots and archives require regeneration before submission.

## Native editing menu — build 23 (2026-10-27)

Removed the dedicated Paste button. The expression UITextView keeps native
selection and editing menus with an empty input view by default, retaining the
calculator keypad. A keyboard button explicitly enables the system keyboard.
Duo UI regression passed: copy a result, clear, long-press the expression, choose
native Paste, verify the pasted value, no keyboard, and a reachable equals key.
Signed build succeeded and installed/launched on the physical Duo.

## Configurable Quick Calc tabs — build 24 (2026-10-27)

Added on-device saved tabs with names, formulas, input labels/units/defaults,
edit/duplicate/delete controls, and an original-engine formula evaluator. Power
now solves any two of R/I/V/P for a passive DC resistive load, with SI prefix
selectors, input/calculated labels, and explicit degenerate/overflow errors.
All QuickCalcTests passed including six input pairs, zeros/invalid values, custom
formula evaluation, saving/restoring/deleting tabs, and invalid template rejection.
Duo UI tests passed for creating a tab and reopening it after app restart, native
paste without keyboard, and the Power example. Final visual-only change highlights
computed values. Signed build and packaged dependency audit passed. Installed
on the Duo and visually verified 12 V / 0.5 A produces 24 Ω / 6 W. Custom formula
unit labels are descriptive; arbitrary inverse solving and AC phasors are not
part of this update.

## Graphing and per-tab input method — build 25 (2026-10-27)

Added up to four persisted real y=f(x) curves, native grid/axes, pan, pinch/button
zoom, reset, and tap inspection. The original math engine compiles each function
once per sampling run. Sampling is bounded, runs off the main actor, and breaks
at detected discontinuities/non-real points. Explicit functions only; narrow
features and unsampled discontinuities can be missed.

Added saved Keyboard/Keypad choice per Quick Calc tab with backward-compatible
optional decoding. Power defaults to Keypad. Numeric entry supports native text
selection, digits, decimal, EE, sign, clear, delete, and Next. Switching input
methods preserves current formula values. QuickCalcTests and GraphTests passed;
coverage includes function values/domains, 1/x gap handling, unsupported input,
zoom bounds, selection/exponent editing, old tab decoding and saved choices.
Duo UI test passed keypad Power entry with no system keyboard, switching methods,
computed 6 W result, graph rendering/trace/zoom/reset. Inspected graph screenshot
from the passing test and visually verified the full Power keypad fits the
unfolded Duo simulator. Signed device build and dependency audit passed. Device
installation/launch succeeded; physical screen inspection was unavailable during
a phone/VoIP call.

## Quick Calc input menu — build 26 (2026-10-27)

Moved the worksheet's Keyboard/Keypad selector into the … options menu under
Input method. The selected method has a checkmark; persistence and Power's
keypad default remain unchanged. Signed build succeeded and installed/launched
on the Duo. The existing keypad/graph UI regression now selects both methods
through Tab options rather than the removed segmented control.
The updated Duo UI regression passed, including keyboard appearance/hiding and
Power keypad calculations after using the options menu.

## Cursor preservation and key haptics — build 27 (2026-10-29)

Text-view synchronization now suppresses delegate feedback while applying model
text and selection, preventing UIKit's temporary end selection from overwriting
the intended caret. Native selection/typing/paste still update bindings. Result
chaining only starts at the end with no selection; an operator pressed inside a
completed expression edits at that cursor. Added a soft, low-intensity impact on
calculator, programmer, converter, and Quick Calc keypad actions.

Cursor regression tests cover repeated middle deletion/insertion with synchronous
selection callbacks, range replacement, and native edit/selection propagation.
Model tests cover operator editing after evaluation and normal answer chaining.
All eight editor/model tests passed. The native Paste UI test focuses the editor
before long-pressing to avoid an unfocused-menu timing failure in the initial run.
Signed build and packaged audit passed; build 27 installed and launched on Duo.
Haptic intensity requires physical feel assessment; the simulator cannot verify it.
The final focused native-Paste UI regression passed with the keypad visible.

## Graph above equations — build 28 (2026-10-29)

Graphing now uses a vertical layout at every width: plot above the equation entry
panel, including the unfolded Duo. The equation list retains its own scrolling.
Signed device build succeeded.

## Series / parallel animation and deployment

The component preview uses the Workout plate calculator's 0.48-second spring
and 0.72 damping: components slide, fade, and scale into/out of the network;
existing components spring into position when topology or count changes. The
parallel rails fade with topology changes, symbols crossfade between R/L/C,
and component values and equivalent totals use numeric text transitions.
Selection haptics accompany topology/type and add/remove actions. Reduce Motion
uses opacity-only transitions and disables layout springs.

Targeted checks: QuickCalcTests includes all six component/connection cases,
zero and invalid values, extreme scales, and overflow. The network UI test
switches topology/type and adds/removes a capacitor while checking live values.

## Shared variables, graph transfer, and Greek names — build 57 (2026-11-29)

Added persistent numeric variables across all seven modes, graph transfer from
Calculator/CAS, Greek and subscript identifiers, automatic CAS Solve selection
for plain equations, and a focused graph editor that remains visible when
editing later rows. Simplified the landscape editing header after reviewing
the first UI screenshots. Existing device history and plots were preserved.

Validation: all 97 Swift unit tests passed, and two simulator UI journeys passed
covering all seven modes, persistence after relaunch, CAS equation/system/matrix
and integral results, shared coefficients, graph transfer, custom Greek names,
axis locking, and portrait/landscape editing. After the final layout refinements,
all 18 GraphTests and both UI journeys passed again. The Node CAS suite passed
its 77 existing checks plus ten shared-variable/Greek checks. Signed device build
and distribution audit passed; build 57 installed and launched on the physical
Duo. The final Device Hub screenshot showed the installed CAS layout, but tap
commands failed with `noWindowsAvailable` even after reacquiring and raising the
window. Final physical tap-through therefore remains unverified; simulator
interaction coverage is not a substitute for that device check.

Physical Duo follow-up (2026-11-29): after restarting Codex, repeated remote taps
and drags worked long enough to verify Plot closes the editor, the equation list
scrolls, equation 2 opens with the full editor/keypad visible, the Letters/Greek
picker is readable, and tapping X changes the lock indication while the plot
remains visible behind the axes popover. Cancel restored the original axis
settings. Existing A/B expressions were not edited. Before the CAS portion, the
automation layer again returned `noWindowsAvailable`. Quitting Device Hub with
"Quit and Keep Simulators Running", reopening, and choosing View Screen did
not restore input this time. The user previously confirmed manual mouse input
works. This isolates the remaining blocker to the remote automation path;
physical CAS and remaining mode interactions are still pending.

## Physical app audit and shared workspace — builds 58–59 (2026-11-29)

Physical build 57 tap-through completed before the layout update:
- CAS: `2x+26=100` -> `{37}` with automatic Solve selection; a linear system
  -> x=2,y=1; matrix inverse -> [-2,1;1.5,-0.5]; integral exp(-x) over
  0..Infinity -> 1. Invalid `5+` recovered to 7 after adding 2.
- Calculator: stacked 1/3; focusing the original expression preserved it and
  the cursor during keypad edits. An operator without focusing continued from Ans.
- Converter: 12 m -> 1200 cm; swapping units -> 0.12 m from 12 cm.
- Programmer: 12+3 -> decimal 15, hex F, octal 17, binary 1111.
- Quick Calc: 12 V and 0.5 A -> 6 W and 24 ohms.
- Series/parallel: 10 and 20 ohms -> 30 ohms series / 6.66667 ohms parallel.
- Graphing: CAS transfer appended a new equation without replacing A/B; out-of-
  window x^2 reported no visible points. Greek alpha created a slider, changing
  it to 10 moved the curve, hiding it removed the curve, and CAS alpha+2 -> 12.
  The test alpha graph row was left hidden; the original A/B rows were preserved.

Two discovered CAS issues were fixed: raw JavaScript errors for incomplete
operators are replaced with actionable guidance, and narrow result views stack
expression/result so engineering suffixes are not hidden in a half-width column.
The Node CAS checks pass, including malformed-input guidance and recovery.

Build 58 introduced the shared equal-pane workspace and key label/style across
all seven modes. Physical screenshot confirmed full-height keypad use. The user
confirmed left/right dragging and laptop placement worked. Subsequent user
feedback identified book-mode overlap due to the sidebar: build 59 converts the
physical screen center into local workspace coordinates only when partially
folded. Fully open retains equal available-space halves. The handle is now below
the keys, follows the drag with a spring snap, and is hidden only when fully closed.

Initial focused tests: 19 CAS/layout tests passed. Build 58 simulator UI journeys
for all seven modes/shared variables and CAS invalid-input recovery passed. The
keyboard-opening step of the graph journey stalled; an app main-thread sample
identified synchronous becomeFirstResponder during SwiftUI layout. Focus and
input-view reload are now deferred until that update has finished.

Device documents and preferences were backed up under
`/private/tmp/clockwork58/device-backup` before the in-place update. Build 58's
signed payload and dependency/license audit passed. Device Hub input later
returned noWindowsAvailable; no further connection-debugging was attempted.

Final follow-up: all six hinge/workspace geometry tests and both cursor/editor
tests passed. The Duo simulator graph transfer/Greek-entry/rotation UI journey
passed after the asynchronous focus fix. The user confirmed build 59's physical
book-mode boundary and fully-closed-only handle hiding were correct.

Build 60 refines motion: drag state lives in the keypad subtree, uses the fixed
workspace coordinate space, and animates a single absolute position. Removed
competing spring/offset/scale effects; docking uses a short ease-out and posture
changes ease pane sizes/positions and handle visibility. Reduce Motion disables
these animations. The final docking/all-mode keypad UI journey passed on iPhone
17 Pro Max (iOS 26.5), including menu placement, dragging, bottom-handle location,
full-height keys, cross-mode placement, and portrait placement. The same docking
test on the initially closed Duo simulator could not find its intentionally hidden
handle, so that run was not counted as a docking pass.

Build 60 signed build and distribution/license audit passed. Installed and
launched on the physical Duo. Final motion quality still requires subjective
feedback; automated docking checks verify positions and gestures, not perceived
smoothness.

Build 61: the bottom handle requires a 0.5-second hold. Pickup adds a subtle
lift, highlighted handle, and soft impact; release adds a softer impact. The
results pane slides in the opposite direction continuously while dragging.
Crossing halfway swaps sides; releasing earlier returns to the original side.
Both pane positions share fixed-coordinate motion in a lightweight container.
Reduce Motion suppresses the lift/snap animation; accessible position actions
remain available. Existing fold and fully-closed handle rules are preserved.

Six Workspace geometry tests passed. The expanded shared keypad UI journey
passed on iPhone 17 Pro Max / iOS 26.5 (36.57 seconds), covering quick-swipe
rejection, return before midpoint, half-second hold and docking, mode changes,
keypad height, bottom handle, and portrait placement. The first run exposed
GestureState resetting before onEnded; committing from the final gesture value
fixed the release. A simulator runner launch failure required a simulator restart
before the successful rerun. Signed device build and distribution audit passed;
build 61 installed in place on the physical Duo. Haptic feel and perceived
smoothness require hands-on confirmation and are not asserted by simulator tests.

Build 62 removes the hold delay at the user's request. Touching and dragging the
bottom handle immediately picks up the keypad; pickup/drop haptics, continuous
opposing pane motion, midpoint docking, and existing fold rules remain intact.
Updated accessibility guidance and README. The shared keypad UI journey passed
with zero-duration presses for both short-return and full-swap drags, followed by
mode and portrait layout checks. Signed device build and distribution audit
passed; installed build 62 in place on the physical Duo.

Build 63 replaces the generated result-format Picker label with a custom Menu
label: a single-line, scalable title and chevrons. The native Picker label ignored
line limits in the first visual check; the custom label was visually verified
in landscape with the results pane on the right, showing the complete
Engineering (SI symbols) title on one line.

Added shared 0.22-second, Reduce Motion-aware transitions for opening/closing the
inline Variables panel, saving/deleting variables, variable errors, CAS action
changes, Quick Calc tab changes, and graph equation list changes. Variables
buttons use the existing press-feedback style and retain the accent color.
Native menus/popovers retain system presentation animations. Key press animation
and graph editor auto-scroll now also honor Reduce Motion.

Existing all-mode shared-variable journey and live-format-change UI checks passed
on iPhone 17 Pro Max / iOS 26.5. Format verification used a staging-only launch
configuration with the keypad on the left. The test runner initially hit its
intermittent simulator busy-launch error; rerun after boot passed. Final signed
build, distribution audit, and whitespace checks passed. Animation feel on the
physical Duo remains a hands-on assessment.
Build 63 installed in place and launched successfully on the physical Duo.

Build 64 adds crossfades between app modes and persistent graph layout choices:
plot-left/equations-right (default), plot-right, stacked, and a temporary expanded
plot with restoration of the previous layout. Narrow windows stack; partial book
and laptop folds align browsing panes to the physical hinge. Graph panels keep
stable view identities while their frames animate. Editing moves equations below
the plot and opens the shared half-workspace keypad; Plot/Done reverses this.
Layout selection, entering/exiting editing, keypad visibility, and full-plot
expansion/restoration all animate, respecting Reduce Motion.

Nine workspace geometry tests passed, including new graph layout, narrow-window,
full-plot, book-hinge, and laptop-hinge cases. Three UI journeys passed: all-mode
shared variables; graph layout selection/editing/expansion/restoration and CAS
switching; Greek/subscript transfer, second-equation editing, axes, and rotation.
Reviewed screenshots of default wide browsing, half-screen graph keypad, and
expanded plot. Signed device build, distribution audit, and diff checks passed.
Physical animation smoothness and hinge transitions still need hands-on evaluation.
Build 64 installed in place and launched successfully on the physical Duo.

Build 65 replaces the graph layout menu with a bottom plot handle. Immediate
left/right drags select the plot side; upward drags stack it above the equations.
Both frames interpolate continuously during the drag and settle on release;
pickup/drop haptics and accessibility placement actions are provided. The
separate full-screen control remains. The graph handle yields to the keypad
handle during editing and is hidden in full-screen, closed, or narrow layouts.
The updated graph UI journey passed (24.19 seconds), exercising all three drag
directions, editing, full-screen restoration, and mode switching. Reviewed the
wide screenshot: view/menu button absent and bottom handle visible. Signed build,
distribution audit, and whitespace checks passed; build 65 installed on the Duo.

Build 66 adds matching bottom drag handles to both graph panes, shared keypad/
pane pickup styling, equation previews fitted to their actual rendering bounds,
and Variables beside the equations. Locked axes now allow pan/pinch exploration
with Reset restoring the saved view; +/- controls hide while axes are locked.
Matching undo/redo controls cover Calculator, CAS, Graphing, Converter,
Programmer, and Quick Calc inputs/settings, without deleting calculation history.

Mode switching retains the blur/scale/shift transition. Axes stays disabled for
550 ms after a mode change; its popover anchor is attached after the transition
settles. Reduce Motion skips this delay and transition. The final Axes UI journey
passed with blur retained, covering opening Axes, locking, panning, pinching, and
Reset. Other passing checks cover both graph handles, editing/fullscreen layout,
Greek/subscript transfer, undo/redo across modes, workspace geometry/history,
locked navigation, and actual WebKit equation fitting at narrow/wide widths.

Final signed device build, distribution audit, and whitespace checks passed.
Build 66 was verified installed in place and launched on the physical Duo.
UI automation ran on the simulator; physical animation feel remains a hands-on
assessment.

Build 67 replaces the whole-screen blur transition with a shared keypad-cell
morph. Real key frames supply the animation geometry. Common symbols travel to
their new locations; added keys divide from nearby cells and removed keys merge
into neighbors. Rounded silhouettes connect during contact while labels remain
sharp. The overlay lasts 0.46 seconds, briefly gates underlying hit targets, and
is skipped with Reduce Motion. The existing 550 ms Axes readiness guard remains.

All 14 workspace tests passed, including common-key matching, split/merge paths,
and modes without keypads. The all-mode undo/input journey, locked-Axes journey,
and landscape docking/all-mode keypad journey passed. Reviewed simulator video
frames showing the dense CAS keypad merge into the larger converter keys.
Signed device build, distribution audit, and whitespace checks passed. Build 67
installed in place and launched successfully on the physical Duo. Animation
feel on the physical device remains a hands-on assessment.

Build 68 slows keypad morphs to 0.74 seconds with smooth acceleration/deceleration
and limits additional key rounding to three points. Graph transitions map the
key grid into adjoining tiles of the equations pane, joining into one surface
and fading into the equations. The reverse splits that surface into keys;
opening/closing the graph equation editor uses the same transition. Graph pane
motion follows the longer timing. The merge destination uses final workspace
geometry so it does not drift with the pane's presentation frame.

Longer-animation testing exposed dropped early taps: whole-content hit gating
and transparent key hit shapes were removed/fixed. A new tap can finish the
visual overlay while still performing its action. Axes remains guarded until
its transition completes (820 ms mode delay, plus active-morph state).

All 16 workspace tests passed, including panel tiling/reversal and easing.
The graph layout/editor/fullscreen journey passed after final-target geometry
and interruptible interaction changes. The all-mode input/undo journey passed
after the transparent-key hit-target fix, including immediate graph AC input.
The final Axes/pan/pinch/Reset journey also passed. Reviewed recorded landscape
frames showing panel assembly, disassembly, and editor transitions. Signed build,
distribution audit, and whitespace checks passed. Final build 68 installed in
place and launched on the physical Duo; physical animation feel remains a
hands-on assessment.

Build 69 replaces independent growing/shrinking key shapes with a common
subdivision of the source and destination grids. Daughter cells begin as joined,
nonzero-area portions of parent keys; internal dividers open or close as their
functions change. The logical partition, including key gutters, continuously
covers its bounds without overlaps or holes. Actual painted area still reflects
the endpoint layouts' gutters and corner radii.

Graph plot/equation frames and drag-handle spacing now consume the same eased
progress as the key partition. Graph editor changes no longer start separate
frame animations. The outgoing graph remains live briefly so its panes can move
into the next mode's layout. Key fill blends continuously between the theme's
secondary background and main background during graph assembly/disassembly.

Seventeen workspace tests passed, including area/coverage at 21 intermediate
positions in both directions, nonzero daughter pieces, joined internal corners,
reversible panel subdivision, and shared graph progress. The final all-mode
input/undo and Axes/pan/pinch/Reset journeys passed. The fullscreen journey
exposed hidden equation controls in accessibility; fullscreen now removes that
pane and restores it on return. The test checks absence instead of querying
hittability of a removed element, avoiding XCTest's blocking missing-element
retries. The final graph layout/editor/fullscreen journey passed. Reviewed
recorded mode/editor transitions, including the moving panes and color blend.

Final signed device build, distribution audit, and whitespace checks passed.
Build 69 installed in place and launched successfully on the physical Duo.

Build 70 adds a subtle (up to four-point) curve to exposed divider junctions
during key subdivision/merging. The curve eases back to the original endpoint
silhouettes and does not puncture fully joined interior corners. Partition
geometry, timing, and graph movement are unchanged. All 17 workspace tests,
the signed device build, distribution audit, and whitespace checks passed.
Build 70 installed in place and launched successfully on the physical Duo.

Build 71 adds a reversible gutter-flow phase: cell motion begins first, then
gaps fill/drain through the middle of the transition before final separation.
Exposed junctions soften up to ten points. A temporary blurred alpha mask,
thresholded to a crisp silhouette, creates fluid connections and rounded
negative-space pockets; text stays outside the mask. Accent color flows within
the connected silhouette. The mask radius returns to zero at both endpoints.

All 17 workspace tests passed, including staged gap opening and exact reverse
fusion. The graph layout/editor/fullscreen UI journey passed. Reviewed recorded
frames showing connected shapes filling the gaps and separating in reverse.
Signed build, distribution audit, and whitespace checks passed. Build 71
installed in place and launched successfully on the physical Duo.

Build 72 corrects the sharp diamond-shaped gaps seen in the physical Duo's
build 71 recording. After joining the key silhouettes, a two-pass closing
operation expands and contracts the material to round the negative space.
Small gaps shrink into rounded pockets and reopen in reverse. The filter radii
return to zero at the endpoints; text, timing, hit targets, and pane motion are
unchanged.

Reviewed 33 offscreen-rendered stills across division, fusion, and graph-panel
subdivision. The new rendered-mask regression checks enclosed gaps at 40%,
50%, and 60% progress in both directions, rejecting the low area-to-bounds
ratio of sharp concave diamonds. All 18 workspace tests and the graph
layout/editor/fullscreen UI journey passed. Signed device build, distribution
audit, and whitespace checks passed. Build 72 installed in place and launched
on the physical Duo. No new device recording was made, as requested.

Build 73 fixes saved-variable labels that exposed long canonical fractions in
numeric display modes. Calculator/CAS chips and the shared variable panel now
resolve the whole saved value before applying the selected notation. Numeric
labels use four significant digits (for example, `38.46 m`); exact mode,
persisted values, editing, and calculation reuse retain the original precision.
Notation changes notify the UI even without a current calculation result.

All 22 model/notation tests passed, including the reported gm fraction,
engineering-prefix rounding boundaries, disk-value preservation, and reuse in
the original calculation. The save/reuse UI journey and changing chip notation
after clearing the current result both passed. Signed device build,
distribution audit, and whitespace checks passed. Build 73 was installed in
place and launched on the Duo; Device Hub showed the updated app running.

Build 74 gives equations entered in Calculator an explicit mode-specific error:
"You're in Calculator mode. Remove the equals sign (=) to calculate an
expression, or switch to CAS to solve an equation." The check occurs before
numeric evaluation, so equations with unknown variables get the same guidance.
Explicit solve(...) calls and CAS solving remain available.

All 35 engine/model tests passed, including carrying an equation from CAS to
Calculator (clear guidance, original input preserved) and back to CAS (solves
successfully). Signed build, distribution audit, and whitespace checks passed.
Build 74 installed in place on the physical Duo.

Build 75 fixes the empty CAS result observed on the Duo for
`solve(1e9=(10/26)/(x+0.15),x)`. The general solver returned `{}` despite the
valid root `-389999999/2600000000`. Empty single-variable rational solves now
retry a linear numerator and accept a candidate only after substitution into
the original expression yields zero and the denominator is nonzero. The
fallback is limited to equations without other free parameters.

The full JavaScript adapter checks passed, including positive/negative large
coefficients, roots closer to the pole, saved coefficients, no-solution cases,
and an excluded denominator root. All 18 selected iOS CAS/model tests passed,
including exact and numeric rendering of the reported root. Signed build,
distribution audit, and whitespace checks passed. Build 75 installed in place
and launched on the physical Duo.

Build 76 simplifies CAS system entry. The compact Find control discovers
unknowns automatically, with explicit choices in a popover. Add equation and
the semicolon key append a new equation. Dedicated x/y/z, brackets, comma,
variable/function menus, and a distinct Solve key keep system entry on the
keypad; equals inserts equality. Saved variables remain coefficients unless
chosen as unknowns. The result pane scrolls to the answer after solving.

All 11 model tests and both selected CAS keypad UI journeys passed, including
two- and three-equation solutions, automatic/manual unknown selection, saved
coefficients, Greek/subscript discovery, and the eight-equation limit. The
compact variable popover and answer visibility were checked in a further
passing simulator UI run. Signed build, distribution audit, and whitespace
checks passed. Build 76 installed in place and launched on the physical Duo.

Build 77 gives CAS Solve each equation its own numbered editor box, active
outline, and delete button. The shared keypad edits the selected box at its
cursor. Newlines and semicolons in pasted text create separate boxes. Deleting
the last equation leaves an empty editor; backspace at the start of a row moves
to the preceding equation without joining them. The existing expression string
remains the source for solving, undo/redo, and mode transfers.

All 12 model tests and two simulator UI journeys passed. Coverage includes
editing an earlier row without changing another, deleting first/middle/last
rows, Unicode names, pasted systems, preserving the separator at backspace,
automatic unknown selection, and two-/three-variable solutions. Signed device
build, distribution audit, and whitespace checks passed. Build 77 installed in
place and launched on the physical Duo.

Build 78 makes Solve the initial CAS action and places it before Evaluate.
Signed device build, distribution audit, and whitespace checks passed. Build
78 installed in place and launched on the physical Duo.

Build 79 reviews keypad consistency across Calculator, CAS, Graphing,
Programmer, and numeric-entry modes. CAS labels now use Vars, New Eq, and
Evaluate; the action below the editor also says Evaluate. The function menu
groups algebra, trigonometry, and calculus and adds the existing simplify,
expand, factor, and substitution operations. Digit/operator positions, EE,
upper-right delete, and half-workspace sizing stay consistent.

CAS system-entry and variable/operator-column UI cases passed.
The first Xcode process stalled after reporting both cases passed and was
stopped during result collection; its console log retains the passing results.
The separate cross-mode run completed normally with an xcresult bundle.
The cross-mode layout journey passed for Calculator, CAS, Converter, Programmer, Quick Calc,
and Series / parallel, including dragging the keypad and rotation. Signed
build, distribution audit, and whitespace checks passed. Build 79 installed
in place and launched on the physical Duo. Device Hub showed the open Duo
Calculator layout; automated inspection continued in the simulator after a
Device Hub click returned noWindowsAvailable.
