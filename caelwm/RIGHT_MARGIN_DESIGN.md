# Independent right-margin accounting — design and production baseline

Original design status: VERIFIED source inspection and passive file identities.
The owner subsequently approved implementation with the decisions below.
See RIGHT_MARGIN_IMPLEMENTATION.md for current implementation/validation status.
SP01I selector semantics remain authoritative.

## Recorded baseline

Review date: 2026-12-13. Enclosing Stow repository: branch main,
HEAD d2d6d4e00b8ca6b4f43d4cd8a037d85312c5e251.
Latest CaelWM commit: 79f0f95f6f8203502a4ce0a0ea5d86509ff1e1c4
(2026-12-03, "manpages; bias").

All four installed executable files passively match their local build/ artifacts:

| Name | Installed path | Local artifact | SHA-256 |
|---|---|---|---|
| Aureole | /usr/local/bin/aureole | build/aureole | 5bd88153c842ded460a60fcff5ce6462f3b2a0eb49380ab6b1586f26f595bd8a |
| Borealis | /usr/local/bin/borealis | build/borealis | f0930b3a7a90e0cc638c88cc31c0283ef5f097dec7887f85eb9f002bdf89fc81 |
| Aether | /usr/local/bin/aether | build/aether | b78fbf4ee1419fd858837be89fb6f873b48c94513ba48b99f8ba500a614c0d90 |
| Aetherd | /usr/local/bin/aetherd | build/aetherd | f2c3a5511b6372b88e3367255b5f06c4dab823d007a64b7c4d70ac298554a233 |

The owner confirms all four command paths resolve to /usr/local/bin and running
Aureole/Aetherd exactly match their installed executable hashes. Process identity
is OWNER_CONFIRMED; no process probe or application execution occurs here.
Source-to-binary reproduction is NOT_EXECUTED.

SP01I is permanently adopted, with owner-reported normal-session acceptance.
Q01 O2 is adopted; Q02 LTO is not. Current Makefile preserves Aureole's
--passC:-O2 and controller release builds, with no LTO.

The pre-existing, uncommitted aether/policy/rules.nim change adds .layer(Above)
between cpu_watch's spread and group calls. Preserve its complete bytes:
SHA-256 0613e99b17bc28aaffc5ac1ae8a8abbe5677663d7984fb9c3cddea0650951cf0.
It remains outside this documentation change. The source window/layout module hashes
still match SP01I: a116f76a4a9e5ec4b4dcbc612388fdc518e0118869248c180c03e68870b66d95
and 6449a5c924451a95645f910dfd872c5a90d5ad22a0de9d551bf4d096c083b732.

## Defect and production paths

- aether/wm/screen.nim:6-45 defines one margin field and reads ui/gap_width left,
  ignoring ui/gap_width right.
- aether/wm/window.nim:412-424, screenGeometry(), is the single ordinary
  usable-width construction: root width minus twice that left margin.
  display.dimensions() in aether/wm/display.nim returns root width/height only.
- The configuration already supports independent sides: aureolerc:34-35 sets
  Borealis left/right gaps from the corresponding recipe directories, with right
  defaulting to left at initialization. The external aurora helper exposes right
  separately. These are inspected configuration sources, not live settings probes.
- Aureole already stores gapLeft/gapRight independently (model/state.nim:14)
  and subtracts both in horizontal maximize and monocle
  (model/lifecycle.nim:340-342, 469-471, 485-488). Do not change those paths.

A production-source search across Aether, Aureole and Borealis finds no second
ordinary usable-width constructor subtracting twice the left margin. Aether's
two other twice-margin expressions, window.nim:609 and :1028, are near/far
distance comparisons; they are not root-width reconstruction defects.

If W=1200, L=40, R=100, the present area is x=40, width=1120, ending at
1160. The intended right boundary is 1100, so the current area is 60 too wide.
For L=100, R=40, the current area is 60 too narrow. In general the width
error is R-L. Equal margins have zero error.

## Proposed contract

For a root display of width W and height H:

    usable origin X = L
    usable width U = W - L - R
    usable origin Y = T
    usable height V = H - T - B
    usable right boundary = X + U = W - R

L and R are physical exclusions, independent of layout bias. T/B retain their
current top/bottom meaning. Grid gap G separates cells and is subtracted only by
the existing grid calculation; it is not another outer margin. Do not subtract
borders or decoration extents again.

Read an explicit right value, including zero, independently. Recommended missing
right-key policy: inherit L, resolved after directory enumeration so order does not
matter. Distinguish an absent key from an explicit zero. Existing parse errors,
multiple numeric-child behavior and missing-left behavior are not silently repaired.
An empty/malformed right entry must not be treated as an absent key by accident.
The exact malformed-right diagnostic should follow the existing reader contract.

Preserve ScreenGeometry's existing representation: margin is usable X, top is
usable Y, width/height are already usable extents. It needs no right field.
A private/shared ScreenMetrics rightMargin field can carry the configured R
while margin retains its existing left meaning. The public screen margin query
continues returning L. No CLI grammar, opcode, daemon state, history format or
persisted-setting schema change is required. A new right-margin query is outside
the minimal correction.

Ordinary display acquisition has no nonzero monitor origin input. Do not introduce
monitor selection or RandR changes. Supplied ScreenGeometry already supports signed
usable origins. Such areas must be consumed verbatim without subtracting margins
again. If a future display rectangle has origin Ox, the analogous origin would be
Ox+L, but adding that interface is outside this assignment.

## Consumer interactions and preservation requirements

| Consumer | Existing source boundary | Effect of corrected usable width |
|---|---|---|
| Window tile/spread and physical grid APIs | window.nim:1444-1479, 1496-1577, 1769-1905 | Same cell arithmetic; changed U only for unequal margins |
| Layout tile/numeric spread | policy/layouts.nim:306-355 | Same assignment order, explicit-column reflection and --position |
| Automatic cardinal layout spread | policy/layouts.nim:343-347 | Still delegates to ordinary window spread before layout bias acquisition |
| Cardinal tile | window.nim:1458-1465 | Left area keeps source right edge; right area reaches X+U |
| Snap, including near and center sides | window.nim:991-1123 | Right and center coordinates follow corrected usable area |
| Extend, including near/far and corner forms | window.nim:588-711 | Right width reaches X+U; left width keeps source right edge |
| Viewport and horizontally centered video sizes | window.nim:1192-1279 | Same sizing/centering formulas using corrected U |
| Fold and fold --spread | placement.nim:36-58, 77 | Same cell plans; preserve fold's separate vertical-fit check |
| Explode/group explode | placement.nim:133-145, 174, 212 | Same cell plans over corrected U |
| Level, vertical-only snap and size operations | placement.nim:275-285; window.nim size/snap | Valid-area vertical geometry unchanged; any new shared rejection could affect these |

Near/far comparisons remain valid: distance to the left is gx-X; distance to
the right is X+U-(gx+gw). Therefore the existing comparison
gx <= U+2*X-(gx+gw) selects the left on ties even for asymmetric margins and
signed supplied origins. Keep both existing expressions and tie behavior.

SP01I numeric logical column c maps to c under left bias and N-c+1 under
right bias, exactly once. Omitted window columns remain logical N; implicit layout
assignments remain columnOrder(), not that shorthand. Bias must not exchange L/R.

Automatic spread capacity remains max(1, (U+G) div (clientWidth+G)) for positive
dimensions and nonnegative G. Physical left/right and odd center read no bias;
only even center reads authoritative bias. Numeric operations capture bias once;
resident calls retain resident access and physical grid APIs acquire no bias.
Changing U may legitimately change capacity/parity, but never these rules.

Tile fills the resolved cell. Spread preserves client width/height, using signed
division toward zero for centering, including oversized clients and overhang.
Cell remainders stay at the trailing edge; do not redistribute pixels, add a
fit gate, clamp to the display, or change move/resize/history/focus ordering.
Named columns remain the existing automatic spread selectors; tile center stays
invalid. Named top/bottom rows, explicit --row precedence, parser limits and
rejection of mixed cardinal/numeric selectors remain SP01I behavior.

## Numerical regression design

These are independently calculated requested geometries, not observed program
results or predicted server realization. Rectangles use (x,y,width,height).
Default fixture: W=1200, H=800, T=20, B=40, three columns, two rows.
V=740. With G=20, each row has height 360, at y=20 and y=400.

| L | R | G | U | Tile cell width | Physical column x values | Spread x for a 300-wide client | Trailing remainder |
|---:|---:|---:|---:|---:|---|---|---:|
| 60 | 60 | 20 | 1080 | 346 | 60, 426, 792 | 83, 449, 815 | 2 |
| 40 | 100 | 20 | 1060 | 340 | 40, 400, 760 | 60, 420, 780 | 0 |
| 100 | 40 | 20 | 1060 | 340 | 100, 460, 820 | 120, 480, 840 | 0 |
| 0 | 120 | 20 | 1080 | 346 | 0, 366, 732 | 23, 389, 755 | 2 |
| 120 | 0 | 20 | 1080 | 346 | 120, 486, 852 | 143, 509, 875 | 2 |
| 0 | 0 | 20 | 1200 | 386 | 0, 406, 812 | 43, 449, 855 | 2 |
| 40 | 100 | 0 | 1060 | 353 | 40, 393, 746 | 66, 419, 772 | 1 |

For the gap-zero row, cell height is 370 at y=20/390. For a 200-high spread
client, y=100/480 with G=20, or y=105/475 with G=0.
Use equal-margin cases for byte-for-byte baseline requested-geometry comparison,
including all selectors and history/focus effects, not just width assertions.

Detailed cases below use L=40, R=100, G=20 unless stated otherwise:

| Operation / input | Expected requested geometry or outcome |
|---|---|
| Numeric window tile 3 1, row 1 | Left bias (40,20,340,740); right bias (760,20,340,740), with default one row |
| Numeric window spread 3 1, client 300x200 | Left bias (60,290,300,200); right bias (780,290,300,200), with default one row |
| Window tile/spread 3, omitted column | Logical column 3: same two results above with bias sides exchanged |
| Implicit layout assignment, N=3, R=2, P=1..6 | Left physical columns 2,2,3,3,1,1; right 2,2,1,1,3,3; rows 1,2,1,2,1,2 |
| spread 3 1 top --rows 2, client 300x200, left bias | (60,100,300,200) |
| spread 3 1 bottom --rows 2, same client/bias | (60,480,300,200) |
| spread 3 1 bottom --rows 2 --row 1, same client/bias | (60,100,300,200); explicit row wins |
| Automatic spread left/center/right, client 300x200 | Capacity 3; (60,290,300,200), (420,290,300,200), (780,290,300,200), either bias |
| Automatic center, client 240x200 | Capacity 4, cell width 250; left bias (315,290,240,200), right bias (585,290,240,200) |
| Automatic spread, client width 340 vs 341 | Capacity changes 3 to 2: floor(1080/360)=3 versus floor(1080/361)=2 |
| Automatic spread any cardinal, client 1201x200 | Capacity 1; (-30,290,1201,200), showing negative odd-difference truncation |
| Numeric spread 3 1, client 1201x200, left bias | (-390,290,1201,200); do not reject overhang |
| snap left/right/center, source (500,200,300,200) | (40,200,300,200), (800,200,300,200), (420,290,300,200) |
| snap center left/right, same source | (260,200,300,200), (580,200,300,200); half-gap remains 10 |
| extend left/right, same source | (40,200,760,200), (500,200,600,200) |
| cardinal tile left/right, same source | (40,20,760,740), (500,20,600,740); source-based areas, not automatic grids |
| snap near / extend near/far, source (500,200,300,200) | Left distance 460, right 300: near selects right, far selects left |
| Near tie, source (420,200,300,200) | Both distances 380; near selects left, extend far selects right |
| size viewport | (305,20,530,740) |
| size 720p | (-70,30,1280,720); preserve centered overhang |
| Supplied area X=-160,Y=70,U=1060,V=740,G=20; physical tile N=3,R=2,c=3,q=2 | (560,450,340,360) |
| Same supplied area; spread 300x200 in that cell | (580,530,300,200); no second margin subtraction |
| Positive but insufficient width: W=1200,L=40,R=1060,U=100; automatic spread 300x200 | Capacity 1; (-60,290,300,200), either bias/physical selector |
| Zero width: W=1200,L=600,R=600 | U=0; existing automatic spread rejects invalid automatic dimensions before submission/history |
| Negative width: W=1200,L=700,R=600 | U=-100; existing automatic spread rejects before submission/history |

Additional negative/compatibility gates: preserve invalid named/numeric mixtures,
unsupported tile center, malformed qualifiers, target-replacement errors and SP01I
diagnostic precedence. Repeat selectors with changing source x; automatic requested
geometry must remain identical. Verify query counts under remote/resident ownership
and that supplied physical geometry never acquires bias. Test named rows at their
existing argument bounds and both qualifier orders.

A positive U smaller than (N-1)*G can still yield zero/negative numeric cell widths.
For U=10, G=20, N=3, existing arithmetic yields (10-40) div 3 = -10.
No new numeric grid policy is authorized here. Do not silently replace it with
clamping or change successful equal-margin behavior.

## Minimal implementation and verification plan

1. Settle the two semantic decisions below before implementation.
2. Add independent right-margin acquisition in screen.metrics(), preserving the
   existing margin field and screen margin output. Resolve missing-right fallback
   after reading all entries, distinguishing explicit zero.
3. Change only ordinary screenGeometry() width subtraction to W-L-R, using
   checked arithmetic. Retain its existing origin and vertical construction.
   No per-layout corrections or new geometry type fields are needed.
4. Add bounded offline coverage for the real metrics reader and screenGeometry()
   with controlled directories/root-dimension input, not just supplied geometry.
   Existing tile-bias fixtures stub screen acquisition, so they alone cannot catch
   this defect. Add consumer/oracle cases above and equal-margin baseline replay.
5. In a separately authorized implementation stage, check both actual controller
   entrypoints (aether/aether.nim and aether/aetherd.nim), then use approved offline
   tests and isolated builds with unchanged profiles. Preserve all owner source.
   Do not infer server realization or deployment from offline passes.
6. Update current command documentation only as needed to describe existing
   settings, unchanged public margin output and the corrected usable-area contract.
   Keep historical SP01I evidence intact.

This plan does not authorize implementation, runtime testing or deployment.

## Approved implementation decisions

The owner approved these decisions in the implementation assignment:
an absent right key inherits the left margin; an explicit zero remains zero;
equal-margin configurations preserve existing behavior; shared rejection of
invalid usable width is deferred. Existing command-specific validation and
rejection behavior must remain unchanged.

No selector, public-query grammar, monitor-origin acquisition or layout-specific
correction is authorized. See RIGHT_MARGIN_IMPLEMENTATION.md for results.

## Verification and boundaries

Performed: source/configuration reads, scoped Git inspection, SHA-256 comparison of
the eight executable files, and independent arithmetic calculation of the main
margin matrix using Python integer arithmetic with explicit truncation toward zero.
These are documentary calculations, not tests of production code.

Final documentation verification compares all 92 pre-edit component/configuration
and Makefile file hashes, checks the retained owner rule hash, and runs scoped
git diff --check plus new-document whitespace checks. Compiler-token equivalence
for production source follows from unchanged source bytes; no Nim source is edited.
Nim checks, builds, application execution, X11/IPC, process probes, installation,
restarts and commits are NOT_EXECUTED. No historical qualification package is edited.
Design readiness: ready for independent review, with the two decisions identified.
