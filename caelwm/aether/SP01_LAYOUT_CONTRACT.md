# Approved semantic contract and compatibility matrix

OWNER_APPROVED requirements are separate from VERIFIED_SOURCE_FINDINGS and
VERIFIED_BOUNDED_OFFLINE observations. The requirements come from the original
SP01F assignment and resumption amendment. No SP01E transcript is authenticated.

## Automatic physical selectors

`window spread left|center|right` and `layout[s] spread left|center|right` resolve
the maximum whole-client column capacity from current client width and applicable
usable width, accounting for the grid gap between clients. Capacity is at least
one even when the client is wider than the usable area. Left/right select physical
extremes. Odd center selects the unique middle. Even center selects the middle
on Aetherd's authoritative resident bias side. Remote callers use the existing
bias access boundary; resident callers read resident state directly.

Only even automatic center acquires bias. Numeric spread captures it once.
Physical low-level grid APIs acquire none. Luakit's unchanged rule separately
reads bias to choose a cardinal *argument*; that is rule action selection, not a
second transformation of physical geometry. No CLI recursion or normalization IPC
is added. CENTER_BIAS has no role in corrected spread.

The capacity implementation uses unsigned sums after checking positive client and
usable dimensions and nonnegative gap. Each sum is at most `2*high(int)` and fits
uint. With gap zero the quotient cannot exceed high(int); with positive gap the
denominator is at least two and the quotient still fits int. Center uses division
before addition, avoiding `columns+1` or `columns+2` overflow. Shared geometry retains checked
signed arithmetic; arithmetic defects precede any effect. Automatic requests also
validate the complete int32 wire representation before move/resize submission.
This rejects an invalid request; it does not clamp it to the display.

## Compatibility

| Form | Final behavior | Evidence |
|---|---|---|
| `window spread left/center/right` | Automatic capacity, physical column, unchanged-size center | Independent oracle, both profiles/ownerships |
| `layout[s] spread left/center/right` | Delegates to the same ordinary spread action before any layout bias read | Oracle and bias-failure/row/dot-chain fixtures |
| `window spread N L` | Numeric L relative to bias; physical L under left, N-L+1 under right | Exact C2 corpus replay |
| `window spread N` | Logical L defaults to N, matching window tile shorthand | Exact C2 corpus replay |
| `layout[s] spread N [L]` | Existing layout assignment order and --position; explicit L relative to bias once | Exact C2 corpus replay; differs legitimately from window shorthand |
| Numeric or automatic `--rows R --row Q` on window path | Positive values; Q in 1..R; default R=Q=1 | New matrix and negative cases |
| Cardinal layout `--rows R --row Q` | Same as ordinary automatic window spread | Independent matrix |
| Numeric layout `--rows R --position P` | Existing assignment-position selection; --row is unsupported | Exact C2 replay and malformed-input tests |
| `window spread N L top/bottom --rows R` | Restored historical named row: top=1, bottom=R | 504 named-row cases per ownership/profile |
| `window spread N L --rows R bottom` | Same historical parser form with qualifiers before row name | Supplemental row-order tests |
| Named row plus `--row Q` | Explicit numeric Q takes precedence, as in original source | Independent row cases; no new conflict policy |
| `spread left 2`, center/right numeric mixes | Reject ambiguous mixed selectors without mutation | Negative matrix |
| `spread left bottom`, `spread 3 left`, `spread 3 center` | Historically unsuccessful syntax; remains rejected | Original parser source; retained corpus/new negatives |
| Repeated/conflicting same qualifiers, malformed numbers/flags/missing values | Reject without mutation; retain applicable parser diagnostics | Negative and compound replays/new matrix |
| Oversized numeric spread | Preserve width/height; center with truncation toward zero in both axes, including overhang | Exact numeric corpus and new named-row oversized cases |
| Tile | Existing cardinal source areas, numeric behavior and geometry remain unchanged | Literal source span equality and exact replay |

Window spread retains the seven-argument bound. Cardinal layout spread delegates
to that bound; numeric layout spread retains its six-argument bound. Names are
case-sensitive. An explicit window ID retains existing identity/focus rules and
positional restrictions. No new named-column-plus-numeric syntax is introduced.

Malformed inputs that contain no named row retain C2's diagnostic path. Named-row
parsing is enabled only when top/bottom is present. This preserves the previously
corrected precedence and avoids changing an unrelated malformed-WINID diagnostic.

## Geometry, state and scope

The unchanged shared gridTargetArea calculates physical cells. Tile fills a cell;
spread centers unchanged logical client dimensions with signed `div` truncating
toward zero. No remainder redistribution, new fit gate or display clamp is added.
Automatic results depend on size, usable area, gap, row and applicable bias, never
source x. Repeated requests produce identical requested geometry.

Ordinary screenGeometry uses root width minus twice the configured left margin,
root height minus top+bottom spacing and margin/top as origin. Supplied usable
areas support nonzero signed origins and asymmetric exclusions. Separate sibling
decorations are not added to logical client capacity. Existing move int16 narrowing,
uint16/signed-hint dimension interactions, decoration clipping and later fit/RandR
paths remain separate from requested geometry.

Target validation, focus restoration, move-before-resize ordering and source
history functions remain unchanged. Invalid selector/automatic geometry requests
produce no fixture submission/history effects. Actual X11 errors, server geometry,
identity races and persistent transactions remain UNVERIFIED.


## SP01I permanent source adoption

SP01_RUNTIME_TRIAL_ACCEPTED records the owner's acceptance after normal-session
observation of the corrected installed SP01F pair. This is owner-reported runtime
acceptance, separate from SP01I's bounded offline checks and passive file identities.
SP01G was a transcript-only independent review; no standalone package is required.
Production is authoritative; the educational tree is review-only and must not be
installed, activated or Stowed. Source adoption does not install or activate a build.

Tile resizes to fill the resolved cell. Spread centers without resizing, including
windows larger than the cell or usable area; signed division truncates toward zero.
Explicit numeric selection remains bias-relative for both actions. Automatic
cardinal spread derives capacity from current width and gaps, independent of x.

Physical keyboard-to-screen correspondence is an external input-interface concern.
The owner elects sxhkd-side selector translation. There is no ignore-bias option or
keyboard-specific Aether/Aetherd behavior, and SP01I changes no sxhkd configuration.

The independent right-margin accounting limitation is deferred. Ordinary screen
geometry still subtracts twice the configured left margin; SP01I does not correct
separate right-margin accounting. This limitation does not redefine selector rules.

Qualification and source/checkpoint identities are retained exclusively under
experiments/nim-efficiency/SP01I in production. Historical qualification packages
and both controller recovery generations and the Q01 Aureole backup are preserved.
No application execution, X11/IPC connection, new performance campaign or LTO occurs.
