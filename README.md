# Clockwork Calc — offline calculator and CAS for iPhone and iPad

A SwiftUI calculator with stacked fractions, dark mode, history, a matrix-entry
grid, and an offline computer algebra system. **Calculator** mode uses the
original MIT-licensed Swift engine. **CAS** mode uses Nerdamer 2.0.0 (Apache-2.0)
with its embedded decimal.js 10.6.0 (MIT). KaTeX (MIT) renders equations.
The calculator uses an original Swift engine.

## Coming soon to the App Store

Clockwork Calc will be released on the App Store soon for iPhone and iPad.

## Result notation

Choose **Result format** above the expression area. Changing it immediately updates the displayed result in both Calculator and CAS
modes, without adding a history entry or evaluating edits still in progress:

| Format | 4700 | 0.0000022 |
| --- | --- | --- |
| Exact | 4700 | 11/5000000 |
| Decimal | 4700 | 2.2 × 10⁻⁶ |
| Scientific | 4.7 × 10³ | 2.2 × 10⁻⁶ |
| Engineering | 4.7 × 10³ | 2.2 × 10⁻⁶ |
| Engineering (SI symbols) | 4.7 k | 2.2 µ |

Scientific notation uses a coefficient from 1 up to 10 in magnitude, with any
integer exponent. Engineering exponents are multiples of three. SI symbols cover q (10⁻³⁰) through
Q (10³⁰), with engineering powers of ten outside that range. Symbols are display
scale factors, not new variables or an expansion of the unit parser. These modes
use decimal evaluation and format numeric coefficients, complex components, and
matrix entries; symbolic variables remain symbolic. Decimal shifting adds no
rounding beyond the engine's existing numeric precision.

Copy, Ans, and Use result retain the canonical numeric expression so a displayed
prefix cannot be mistaken for a variable or unit. History preserves the display
and restores the chosen notation when recalled. Existing history remains readable,
and the old Exact/Decimal preference migrates automatically.

## CAS mode

Select **CAS** above the expression area. It uses radians and interprets names as
symbols, not units. Use `*` explicitly between a symbol and parentheses.
All computations run locally in a fresh, terminable Web Worker. Nothing is sent
to a server; no runtime code downloads, API keys, Node installation, or CDN are
needed on the device.

For a system, choose **Solve**, enter `x+y=3`, tap **Add equation** (or the
**New Eq** key), then enter `x-y=1`. Each equation has its own editable box and delete
button. Tap a box to direct keypad input to that equation; the active box is
outlined. Pasting equations separated by newlines or semicolons creates boxes
automatically. Tap **Solve** to get `x = 2, y = 1`.
**Find: x, y** automatically discovers unknowns; tap it to choose specific
variables or return to **Auto**. Saved variables remain coefficients unless
selected as unknowns. Systems support up to eight linear equations.
The CAS keypad includes direct `x`, `y`, `z`, `=`, brackets, comma, and next-equation
keys, plus variable and function menus. The `=` key inserts equality; **Solve**
runs the calculation. **Evaluate** simplifies an expression instead of solving
for unknown values.

| Operation | Example |
| --- | --- |
| Combine symbolic terms | `x+x` |
| Expand | `expand((x+1)^3)` |
| Factor | `factor(x^2-1)` |
| Simplify | `simplify((x^2-1)/(x-1))` |
| Substitute | `subst(x^2+1,x,3)` |
| Differentiate | `diff(sin(x^2),x)` |
| Symbolic antiderivative | `integrate(x^2*sin(x),x)` |
| Definite integral, exact when available | `integrate(x^2,x,0,1)` |
| Infinite interval → 1 | `integrate(exp(-x),x,0,Infinity)` |
| Singular endpoint → 2 | `integrate(1/sqrt(x),x,0,1)` |
| Interior singularity → 4 | `integrate(1/sqrt(abs(x)),x,-1,1)` |
| Numerical quadrature | `nint(exp(-x^2),x,0,1)` |
| Limit | `limit(sin(x)/x,x,0)` |
| Solve an equation | `solve(x^3-1,x)` |
| Solve a linear system | `linsolve([x+y=3,x-y=1],[x,y])` |
| Matrix | `matrix([1,2],[3,4])` |
| Matrix multiplication | `matrix([1,2],[3,4])*matrix([1,0],[0,1])` |
| Determinant | `determinant(matrix([1,2],[3,4]))` |
| Inverse | `invert(matrix([1,2],[3,4]))` |
| Transpose | `transpose(matrix([1,2],[3,4]))` |
| Row reduction | `rref(matrix([1,2,3],[2,4,6]))` |
| Rank | `rank(matrix([1,2],[2,4]))` |
| Identity | `imatrix(3)` |

The Examples menu includes a matrix-entry grid for up to **8 × 8** entries.
Matrix cells can contain fractions or symbols. Results can be copied or inserted
back into another expression. Matrix addition/subtraction, scalar multiplication,
and integer powers are also supported. Matrix `/` is element-wise division; use
multiplication by `invert(...)` for inverse multiplication.

CAS also exposes `sqrt sin cos tan asin acos atan sinh cosh tanh exp log log10
abs floor ceil numeric vector dot cross gcd lcm partfrac coeffs`. Here `log`
(and alias `ln`) means natural logarithm. `det`, `inv`, and `integral` alias
`determinant`, `invert`, and `integrate`. Decimal mode requests numeric evaluation;
symbolic terms remain symbolic. Exact CAS rational integers are not restricted
to the native engine's 64-bit range, but memory, input, output, and time limits
still apply. Numerical quadrature uses Double arithmetic.

### Integration and solver behavior

- An indefinite integral returns one antiderivative; **add an arbitrary C**.
  If no closed form is found, the integral remains visibly unevaluated and a
  warning explains that result.
- **Improper integrals** use a verified symbolic antiderivative and explicit
  one-sided limits. Infinite bounds accept `Infinity`, `inf`, or `∞`, with an
  optional minus sign. Interior singularities split the interval; every side
  must converge independently. Tap the information label below a result for its
  complete calculation notes. For example, `integrate(1/x,x,-1,1)` is divergent,
  even though its Cauchy principal value is zero. Reversed bounds negate the result.
- The original MIT analysis module certifies domain boundaries using linear and
  quadratic factors and strictly positive even polynomials, with polynomial
  analysis bounded to degree 16. It handles elementary endpoint limits,
  rational tails, logarithmic endpoints, and polynomial-times-exponential decay.
  It verifies antiderivatives by differentiation and does not use Nerdamer's
  general `limit` routine for convergence decisions. Absolute values are resolved
  separately on each component; restrictions are checked before simplification.
- **Divergent** means an analyzed one-sided primitive limit is infinite.
  **Convergence unresolved** means a required domain, antiderivative, or limit
  rule is unavailable; it does not mean the integral diverges. For example,
  `integrate(exp(-x^2),x,0,Infinity)` remains unresolved, despite its known value
  `sqrt(pi)/2`. No infinite-tail cutoff or numerical guess is substituted.
- Finite continuous real integrals use adaptive Simpson quadrature (absolute
  error target 1e-9). When an antiderivative is available, endpoint evaluation is
  cross-checked against the numerical result. Otherwise the answer is marked
  approximate. Screening and finite sampling are not universal proofs of
  continuity or error guarantees; unresolved domain analysis is rejected.
  `nint` uses the same convergence analysis for improper integrals and reports
  the convergent result numerically. It does not add general numerical improper
  integration capabilities.
- General `solve` may be incomplete. Partial or unresolved sets are flagged;
  candidates must satisfy the original equation. An empty result for a
  single-variable rational equation with a linear numerator is retried by
  clearing the denominator, then checking the root in the original equation.
  This recovers valid roots extremely close to a pole. `linsolve` handles up to eight
  linear equations/variables. Its solution dictionaries are display/copy results,
  not scalar expressions for re-entry.
- Symbolic simplification and matrix pivoting can require domain assumptions.
  Preserve original restrictions and check special parameter values.
- `nint`, bounded `integrate`, `linsolve`, and `rank` are outermost operations.
  Other supported CAS functions can be nested. Arbitrary scripts, assignments,
  user function definitions, and network access are not exposed.

CAS limits: 4096 UTF-8 input bytes, 512 tokens, 32 nesting levels, 128-digit numeric
literals, explicit powers of magnitude at most 1000, matrix dimensions up to 8,
20,000 output text characters, 50,000 quadrature samples, and a **five-second
native deadline** including worker startup. Cancel is available during CAS work.
Each calculation has independent state; timeout/cancellation discards its worker.

## Calculator mode

The original Swift calculator remains available for degree-mode trigonometry
and dimension-checked units. It supports exact fractions within signed 64-bit
numerator/denominator limits; overflow becomes approximately 15-digit arithmetic
with an approximation indicator. Scientific functions, complex arithmetic,
elementary derivatives, and linear/quadratic solving remain available.

```text
1/2 + 1/3
0.1 + 0.2
5 ft + 3 in to cm
60 km/h to m/s
sqrt(-1)
```

Supported unit names (case-sensitive): `m cm mm km in ft yd mi kg g mg lb oz s ms
min h day K L mL Hz N Pa J W`. No Celsius/Fahrenheit offsets or live currency
rates. Calculator `ln` is natural log; `log` is base ten. Calculator expressions
have 256-token and 48-level nesting limits. Use CAS mode for matrices and integrals.

History keeps the last 100 results locally and remembers CAS mode when recalled.
Older history remains readable. Entry uses linear notation; results use textbook
notation. Graph plotting is not included.

## Build and run

Requirements: Apple Silicon Mac, Xcode with iOS SDK and Simulator runtime, and
Homebrew `xcodegen`. Deployment target: iOS/iPadOS 17+.

```sh
brew install xcodegen
Scripts/build-app.sh
open "Clockwork Calc.xcodeproj"
```

Select scheme **ClockworkCalc** and an iPhone/iPad simulator. The app's display name
is **Clockwork Calc**. The Xcode project is **Clockwork Calc.xcodeproj**.
The script cleans old products, builds simulator/device apps, and audits the
packaged device resources and dependencies. For a physical device, choose your
Apple development team under Signing & Capabilities and Run. No App Store or
TestFlight submission has been made.

`project.yml` generates the Xcode project. Bundled assets are committed, so
ordinary builds need no package downloads. Optional maintenance scripts verify
pinned archive hashes before refreshing dependencies:

```sh
Scripts/vendor-math.sh
python3 Scripts/vendor-cas.py
```

## Tests

```sh
xcodebuild -project "Clockwork Calc.xcodeproj" -scheme ClockworkCalc \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -derivedDataPath .build/Tests CODE_SIGNING_ALLOWED=NO test
node Tests/cas-adapter.test.cjs
python3 Scripts/audit-distribution.py
```

Node is only needed for the extra adapter checks, not the app or Xcode tests.
See [validation](VALIDATION.md) and [dependency inventory](THIRD_PARTY.md).

## License

Original app/adapter code is MIT-licensed. Nerdamer is Apache-2.0; its embedded
decimal.js and KaTeX are MIT. Complete notices are bundled and accessible under
About → License notices. Historical GPL prototype commits retain their original
licenses; none of that engine or dataset code is in this version. This remains
an independent calculator app.

## Preview

| Improper integral on iPhone | Improper integral on iPad |
| --- | --- |
| ![Improper integral on iPhone](Screenshots/iphone-improper-integral.png) | ![Improper integral on iPad](Screenshots/ipad-improper-integral.png) |

| Engineering SI symbols on iPhone | Engineering SI symbols on iPad |
| --- | --- |
| ![Engineering on iPhone](Screenshots/iphone-engineering.png) | ![Engineering on iPad](Screenshots/ipad-engineering.png) |

## Release preparation

Version 1.0.0 (build 6) materials are in [Release](Release/RELEASE-CHECKLIST.md):
listing copy, review notes, privacy/support pages, and native App Store screenshots.
`Scripts/archive-release.sh` builds an
unsigned archive by default; configure `TEAM_ID` for signing. Distribution signing,
working public HTTPS pages, and App Store Connect setup are still required.

Build 9 keypad update groups scientific functions above the digits, puts AC
beside the upper-right delete key, and places EE beside 9. Division, multiplication
and subtraction run down the right edge; + and = sit together on the bottom row.
The conversion key is labeled Units (x in CAS mode). Commas are available through
the text keyboard. EE inserts numeric `e`, or `10^` at an empty operand.
The packaged build 6 archive predates these updates; regenerate it before release.

Build 12 adds native Duo support using Xcode 27.1. The calculator stays fixed,
with scrolling confined to the expression and result areas. Unfolded windows
place the full keypad beside the editor/results. See [Duo validation](Release/duo/README.md).

Build 15 adds **Unit converter** to the Calculator/CAS mode menu. Choose a
category and From/To units, enter a value, and read the live conversion. Swap
reverses the selected units; AC clears the value. Supports length, area, volume,
weight/mass, temperature, speed, time, energy, power, pressure, and angle using
Apple Foundation measurement conversions. US and Imperial volume units are
explicitly labeled. The keypad supports decimal values, signs, and EE exponents.

Build 18 adds **Programmer** mode: HEX/DEC/OCT/BIN, 8/16/32/64-bit words, signed
or unsigned display, integer arithmetic, AND/OR/XOR/NOT, and one-bit shifts.
Arithmetic executes immediately and wraps to the selected word width. On Duo,
the mode menu sits above History in the side toolbar; other phones retain the
existing top mode selector.

Build 20 removes the experimental Quick Calculator widget.

## Clockwork Calc — build 22

After calculating, tap an operator to continue from the answer: `2+3 = ×4 =`
returns 20. Editing the expression before tapping an operator continues that edit.
Long-press the expression and choose Paste from Apple’s standard editing menu
to insert clipboard text without opening the system keyboard. The keyboard
icon opens the full keyboard when needed. Ans inserts the newest saved history answer, even after AC
or restarting the app.

Choose **Quick Calc** from the mode menu for live electrical calculations:
- DC/instantaneous power: voltage × current, in watts.
- First-order RC cutoff: 1/(2πRC), in hertz.
- Ideal capacitor sinusoidal RMS current: 2πfCV, in amperes.
- Instantaneous capacitor current: C × dV/dt, in amperes.

Fields use the indicated SI units; `100e-9` means 100 nF. Example fills sample
values; Clear empties them. Quick Calc is a separate live worksheet and does not
add results to expression history. The new bundle identifier is
`com.example.clockworkcalc.ios`; installations with the previous identifier have
separate storage. Existing release screenshots and archives predate this rename
and must be regenerated before App Store submission.

## Configurable Quick Calc tabs — build 24

Open Quick Calc and use **+** to create a saved calculation tab. Set its name,
formula, 1–4 input variables, labels, unit labels, and default values. Use the tab
menu to switch worksheets and **…** to edit, duplicate, or delete one. Tabs save
on-device and survive restarts. Formula fields use finite base-unit numbers;
unit labels are descriptive, not automatic conversions, and trigonometry uses
radians. Custom tabs evaluate one output expression rather than solving an
arbitrary equation for an unknown variable. RC/capacitor starter tabs are editable.

The built-in **Power** tab solves DC magnitudes for a passive resistive load.
Enter any two of R, I, V, and P; the other fields show calculated values. Each
field has µ/m/base/k/M units. Clear an entered field before selecting another
input pair. Calculated values never become inputs automatically. Zero cases
that cannot determine a unique positive finite resistance are explained rather
than guessed. For example, 12 V and 0.5 A produce 24 Ω and 6 W. This implements
the DC worksheet pattern from the requested reference; AC phasor and energy
worksheets are not included.

## Graphing and numeric entry — build 25

The plot's share icon offers **Share JPEG** and **Save to Photos**, with a complete
curve legend and equations. **Black & white for printing** uses a white page and
matching solid/dashed legend samples. Under **Advanced**, **Optimize for ORGBRO X3**
adds 50 mm and 80 mm roll presets (80 mm default), 300 DPI JPEG metadata, larger
text, three-pixel curves, a single-column legend, and high-contrast monochrome
rasterization. Save the image to Photos and import it in Snap & Tag for printing.
The [manufacturer's X3 specifications](https://orgbro.com/product/orgbro-x3-print-pods-mini-thermal-printer-bluetooth-sticker-maker-olive-green/)
list 300 DPI and 50–80 mm media support. Output widths are 591/945 pixels with
approximately 2 mm layout margins; physical printer calibration has not been tested.

Choose **Graphing** from the mode menu. Enter up to twelve graph rows using `x`,
with an optional `y =` prefix. Examples: `sin(x)`, `x^2-2*x+1`, `1/x`, and
`sqrt(x)`. Each curve has a color and visibility toggle; functions save on-device.
Drag to pan, pinch or use +/− to zoom, Reset to restore the window, and tap the
plot to inspect coordinates. Angles use radians. Graphing samples functions
numerically and breaks curves at detected discontinuities or non-real values;
it can miss very narrow features. This version supports explicit `y=f(x)` plots;
implicit equations, inequalities, and polar/parametric plots are not
included.

The graph keypad has a literal **=** key; **Plot** finishes entry. Named rows
such as `M=1/(1-(x/120)^n)` define reusable expressions evaluated at each x, and
`y=(1-x/50)*(101*M)*C` can use M even when its definition appears later. Definition
rows do not draw their own curve; add a row containing `M` to plot it. Free
constants such as n get sliders; defined names do not.

Use a numeric list for a family of curves: `C=[1u,10u,30u,60u]`. The example above
then draws four colored curves with C labels. Graph numeric suffixes include
f, p, n, u/µ, m, k, M, G, and T (`u` means 10^-6). These are scale factors, not
physical units. Lists accept 1–8 values; up to 16 combinations/curves are plotted.
Duplicate and circular definitions are flagged, and undefined real points leave
gaps. Definitions, lists, and slider values save on-device.

Use **Axes** to open a compact popup for X/Y minimum and maximum bounds. The
plot updates as you type while the popup remains open; Cancel restores the
original ranges. Axis ranges save on-device.
New constants in functions such as `a*sin(b*x)` automatically get sliders.
The slider icon also lets you add a named constant with a value, minimum, maximum,
and step. Up to eight
sliders update the graph live; tap a slider's name to edit its settings or its
minus button to remove it. Slider definitions and values survive restarts.

Tap a function to open the graph keypad. It includes x, trig functions, powers,
parentheses, EE, and a **Vars** menu for saved constants and additional functions
and symbols. **Plot** closes the keypad; the keyboard icon switches to the system
keyboard. While entering a function, the keypad uses half the available space:
the right half in wide windows and the bottom half in narrow windows. The graph
stays above the equation area.

Each Quick Calc tab has a saved **Keyboard / Keypad** setting, available in the
**…** options menu and in Configure tab. Existing saved tabs retain their formulas.
Power defaults to Keypad; other tabs default to Keyboard. Tap an input field to
choose it, then use the on-screen number pad. EE inserts an exponent; ± changes
the exponent sign when entering one, otherwise the number sign. Next selects
the next field. The standard editing menu remains available in number fields.

## Shared variables and graph transfer — build 57

Saved numeric variables persist across app launches and are available in every
mode. Use **Variables** beside an input to save, insert, edit, or delete a value.
Variable labels follow the selected result format and use four significant
digits in numeric modes. Exact mode and the stored value keep full precision.
Graph sliders share their numeric values with this library; graph formulas and
list definitions remain local to the graph. CAS keeps solve, integration, and
differentiation variables symbolic even when a saved value has the same name.
Programmer mode accepts integer values that fit its selected word size.

Use **Graph** in the Calculator or CAS expression header to send an expression
or result to Graphing. This appends a row and opens its editor without replacing
existing plots. Explicit functions such as `y=α_1*x+C_2` are supported. A
one-variable equation can be graphed as its left side minus its right side to
inspect zero crossings. Rearrange implicit two-variable equations as `y=…`
before sending them; implicit-curve plotting is not supported.

In the graph keypad, choose **Vars → Letters → Greek letters**, or enter a
custom variable name. Names support Greek letters and subscripts such as
`C_1`, `α_2`, and pasted `C₂`; previews render the subscripts mathematically.
Per-equation independent and dependent variable names support the same syntax.

## Animated series / parallel calculator

Choose **Calculation mode → Series / parallel** for ideal resistor, inductor,
or capacitor networks. Enter 2–8 values with independent SI units; the circuit
rearranges between series and parallel and the equivalent value updates live.
Add/remove components, reset the example, or copy the equivalent result. Motion
respects Reduce Motion. Inductors are uncoupled; the model excludes tolerances
and parasitics. Zero is a short for R/L and an open for C. Invalid, negative,
nonfinite, or out-of-range values produce an inline error.

## CAS equation entry — build 41

In CAS mode, choose **Solve**, enter a plain equation such as `2*x+3=9`,
set **Solve for** to `x`, and tap **Solve**. The **= sign** button inserts an
actual equation sign; **+** adds an equation separator. For a linear system,
enter `x+y=3; x-y=1` and set the variables to `x, y`. Single-variable
expressions without an equals sign are solved equal to zero. Use **Evaluate**
for algebra commands, matrices, derivatives, and integrals. Systems currently
require linear equations; general single-equation solving may return incomplete
solutions, as indicated in the calculation notes.

### Keypad placement

All seven modes use the same keypad sizing, key styling, spacing, and haptics.
The custom keypad fills one half of the workspace. In a wide window, drag the
handle below the keys left or right, or use its position menu. No hold is required. The selected side
is shared across modes. Tall or narrow windows put the keypad below the display.
Only the display and input area scroll; the keypad remains reachable.

On Duo, partially folded book/laptop layouts align the panes to the physical
screen midpoint, accounting for the sidebar and navigation bars. Fully open
layouts use equal halves of the available window. The bottom handle remains
visible when partially folded and disappears only when fully closed. Dragging
lifts the keypad with a soft haptic, slides the display aside continuously, and
eases into the chosen side on release with another soft haptic; folded-layout changes animate
as well. Reduce Motion disables these transitions. Quick Calc's system keyboard option remains available
under its tab options; keypad docking applies to the app's custom keypads.

### Graph display layouts

Graphing opens with the plot on the left and equations on the right in wide
windows. Drag either pane’s bottom handle left/right or up/down to place it beside, above,
or below the other pane. Both handles use the keypad’s pickup, haptics, movement,
and settling animation; narrow windows stack automatically. The
expand button fills the workspace with the plot and restores your chosen layout
when tapped again. Editing an equation slides the equations below the plot and
opens the custom keypad in the other half of the workspace. Plot/Done restores
the browsing layout. Pane changes and app-mode changes animate; Reduce Motion
turns these transitions off. Partially folded Duo views respect the hinge.


Undo and redo controls use the same compact bordered style in every mode. They
restore the current mode’s input and settings, including programmer operations,
converter units, Quick Calc values, component networks, and graph edits/navigation.
Making a new edit after undo starts a new branch; calculation history is retained.
Mode changes morph the custom keypad over 0.74 seconds. A shared partition cuts
existing key space into children or closes divisions to join neighbors; new
keys do not grow from dots. Gaps fill and drain in a reversible flow, with
curved connections and rounded pockets of negative space. A closing pass rounds
the gaps themselves so they shrink into smooth droplets instead of pointed diamonds.
The partition covers the same keypad footprint
throughout, including the gutters between keys. Labels change as functions do.

Graph panes, keys, and drag-handle spacing share one progress value. Entering
Graphing joins the keys into the equations pane while their gray blends into
the background. Leaving reverses the effect, with the outgoing graph kept live
until its motion finishes. Opening and closing a graph equation editor uses the
same timeline. New taps finish the overlay without dropping the action. There
is no whole-screen blur; Reduce Motion skips the effect.

In Graphing, saved Variables are beside the equations. Locking either axis hides
the +/− buttons and remembers the configured view. Pinching or dragging the plot
still explores freely; Reset appears after movement and returns to the locked
range. The saved locked view is retained when reopening the app. Equation
previews fit their actual padded bounds after font loading and pane resizing;
long unformatted expressions can grow vertically in the equation list.

The Axes button stays disabled briefly during a mode change, then attaches its
popover after the transition settles. Reduce Motion removes this delay.
