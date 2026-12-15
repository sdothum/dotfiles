# Independent right-margin implementation — validation report

Status: source/static/offline validation VERIFIED within the boundaries below.
Installed correction: VERIFIED by passive executable inspection (see current review below).
Additional candidate builds: NOT_EXECUTED; redundant for the installed correction.
Owner runtime trial: NOT_EXECUTED; procedure ready, subject to running-daemon identity.

## Implementation

- aether/wm/screen.nim adds rightMargin to the internal ScreenMetrics object.
  The existing value() reader parses ui/gap_width right. A presence flag
  distinguishes absent from explicit zero; fallback to the final left margin
  occurs after enumeration. Existing empty-directory and malformed-value behavior
  is retained by using the same reader. The public screen margin query still
  returns the left value.
- aether/wm/window.nim changes only screenGeometry() usable width to
  dimensions.width - (result.margin + metrics.rightMargin). Summing before
  subtraction retains the equal-margin checked-arithmetic boundary of the former
  doubled margin. Origin, vertical extent and command-specific validation remain.
- No layout operation, selector, bias acquisition, gap formula, snap/extend
  procedure, geometry type, wire format, history implementation or Aureole source
  is changed. The separate manpage rule defect remains untouched.

The owner-approved decisions are implemented: missing right inherits left, explicit
zero is respected, equal margins retain existing behavior, and shared invalid-width
rejection is deferred. No installation or activation follows from source adoption.

## Regression sources

aether/tests/test_right_margin.py executes real metrics acquisition and ordinary
screenGeometry() with temporary settings/root dimensions, plus complete verbatim
production parser/selector/geometry procedures. IPC, X11, history persistence and
focus effects are replaced by in-memory records. An independent Python oracle
checks the design's literal expected geometry. A separately compiled immediate
pre-edit fixture supplies equal-margin/supplied-area reference observations.
Neither application executable is run.

Two existing suites needed fixture maintenance to compile against SP01I:
test_layout_bias.py and test_tile_bias.py now extract the shared grid/cardinal
helpers. Explicit rejecting automatic-dispatch stubs satisfy module dependencies
in numeric-only fixtures; the new suite executes the actual automatic path.
The tile fixture also supplies the layer API required to compile the preserved
owner rule, without claiming to test layering behavior.

The old tile suite expected explicit numeric layout spread to ignore bias.
That pre-SP01I assertion conflicts with the adopted SP01I contract. It is replaced
with independent left/right geometry expectations, including unchanged client
dimensions, signed centering and larger grids. Production spread code is unchanged.
All other previous assertions remain.

## Verification actually executed

All final commands below exited 0. Final static checks and both new fixture
compilations emitted no warnings or errors.

    /usr/lib/nim/bin/nim check --hints:off --path:aether --nimcache:build/right-margin-20261214-01/check-aether-final aether/aether.nim
    /usr/lib/nim/bin/nim check --hints:off --path:aether --nimcache:build/right-margin-20261214-01/check-aetherd-final aether/aetherd.nim
    python3 aether/tests/test_right_margin.py --baseline build/right-margin-20261214-01/before --evidence build/right-margin-20261214-01/regressions-complete -v
    python3 aether/tests/test_tile_bias.py
    python3 aether/tests/test_layout_bias.py --offline
    python3 aether/tests/test_group_navigation_source.py
    /usr/lib/nim/bin/nim c -r --hints:off --nimcache:build/right-margin-20261214-01/group-cache --out:build/right-margin-20261214-01/test_group_navigation aether/tests/test_group_navigation.nim
    git diff --check -- aether/wm/screen.nim aether/wm/window.nim aether/tests/test_tile_bias.py aether/tests/test_layout_bias.py

The --evidence directory is created exclusively; use a fresh name for another run.
Recorded test invocations set DISPLAY empty and use an unavailable XAUTHORITY.
The existing layout suite runs only its explicit --offline selection; the socket
IPC class is not executed. No live/private X server or daemon is started.

| Scope | Result |
|---|---|
| New margin suite | 7 test groups; 635 observations, including 138 immediate-baseline observations |
| Existing tile suite | 2 tests; 6,206 production-path placements; 352 invalid-cell and 18 query-failure assertions |
| Existing offline layout suite | 6 tests; 68 explode records / 612 client geometries; 924 reflected plans / 2,352 geometries; 8 snapshot/purity scenarios |
| Group source suite | 4 tests |
| Group unit suite | 8 tests |
| Production entrypoint static checks | Aether and Aetherd exit 0 |

New coverage includes both directory-creation orders; absent/zero/equal/asymmetric
right settings; missing-right and explicit-zero placements; malformed and empty
right entries; unchanged public margin query; both zero margins; nonzero/zero grid
gaps; numeric/default/implicit cells and rows; automatic odd/even centers; remote
and resident bias reads/failures; width-capacity thresholds; unchanged-size
overhang; snap/extend near/far and ties; cardinal tile; viewport/video; fold and
explode cell calculations; signed supplied usable origins; positive insufficient
width; zero/negative ordinary usable width; and zero/negative requested numeric
cell sizes. Equal-margin replay includes invalid widths, preserving the existing
command-specific behavior rather than introducing a shared guard.

No unexpected production-geometry difference is observed within this scope.
Changes under unequal margins and SP01I capacity/parity changes follow the
approved corrected usable area.

## Setup failures and qualification limits

The initial new fixture compilations stopped on missing sequtils, an incomplete
history-stub signature and a missing error-module import. A supplied-area comparator
then compared intentionally different ordinary metrics as well as matching supplied
geometry; the equal-margin comparator setup was corrected. Failed fixture directories
and compile logs are retained. No production change was needed for these failures.

Existing suites initially failed to compile because their extraction lists omitted
SP01I helpers/overloads. After dependency updates, the obsolete spread expectation
failed and was corrected against the explicit adopted contract. Initial existing-suite
logs and baseline test sources are retained under the isolated build directory.

One initial mutation command exceeded the process argument limit before execution;
the bounded replacement command then succeeded. A direct existing-suite run also
regenerated its pre-existing ignored Python bytecode cache. No production build
artifact or installed executable was overwritten.

Real IPC transport, X11/server realization, hints/decorations, asynchronous errors,
identity races and durable history remain UNVERIFIED here. Offline observations
do not establish runtime acceptance. Signed origins are tested only through
already-supported supplied usable areas; no new monitor-origin acquisition exists.

## Current installed baseline and compiler profile — 2026-12-14

The owner intentionally updated cpu_watch and installed new controllers during
candidate preparation. Those changes supersede the earlier executable baseline.
The latest rule is preserved byte-for-byte: .snap(Top, Right), .layer(Above),
.group(GroupDesk). Its SHA-256 is
f57dc95de65dc69cdf39195db07d6f59becfa0036d94a864a56300a37cce391e.
The earlier offline suites predate this latest owner rule; they do not validate
its new behavior. Its existing introductory comment is untouched.

| Executable | SHA-256 of both build/ artifact and /usr/local/bin file |
|---|---|
| Aether | 5ab5d63d3d39302d0853c996800b754f1034b47f018781e1dcfd2229314e8899 |
| Aetherd | e4a4902ac5a5680390d64086c102c121a9df96e404c9624c6a612022a8363c9b |
| Aureole | 5bd88153c842ded460a60fcff5ce6462f3b2a0eb49380ab6b1586f26f595bd8a |
| Borealis | f0930b3a7a90e0cc638c88cc31c0283ef5f097dec7887f85eb9f002bdf89fc81 |

Evidence: build/right-margin-20261214-01/installed-review-01/.
baseline.json and baseline.sha256 pin current source and eight executable files.
Retained generated C, objects, build records and executable disassemblies provide
passive evidence; no application or compiler was executed for this review.

VERIFIED: both installed controllers contain the independent right-margin correction.
Their build/ counterparts are identical by SHA-256. In both executables, metrics
recognizes gap_width right, stores the parsed value at ScreenMetrics offset 16,
sets a separate presence flag, and copies left (offset 8) to right only when
that flag is false. Thus explicit zero bypasses fallback. screenGeometry calls
metrics and root dimensions, adds left and right from stack offsets 8 and 16,
and subtracts the sum from root width with overflow branches. This is direct
machine-code evidence, not a conclusion drawn only from source or timestamps.
Generated C independently agrees with the current corrected source. Full
source-to-binary reproducibility and runtime behavior remain UNVERIFIED.

The unchanged Makefile recipes are:

```sh
/usr/lib/nim/bin/nim c -d:release --warnings:on --path:aether --nimcache:build/nimcache/aether --out:build/aether aether/aether.nim
/usr/lib/nim/bin/nim c -d:release --warnings:on --path:aether --nimcache:build/nimcache/aetherd --out:build/aetherd aether/aetherd.nim
```

These commands are documented, not run here. Generated C identifies Nim 2.4.2,
Linux amd64 and GCC. Recorded C compilation uses:
`-w -fmax-errors=3 -fno-strict-aliasing -pthread -O3 -fno-ident -fno-math-errno`
plus the existing Nim and project include directories. Link records retain
`-pthread -pthread -lrt -lm -lm -lxcb -ldl` (Aetherd has two -lxcb entries).
Full object lists and commands are retained in the copied build records.
No O2 override, LTO or memory-manager override is added. Q01 O2 applies only
to Aureole; the previous controller-profile blocker is resolved.

No further candidate compilation or installation is needed to deliver this
correction: the owner-installed files already contain it. The two earlier
candidate-preparation attempts stopped before invoking a compiler, first on the
new rule identity and then on concurrently changed production executables.
Their directories remain retained. No successful candidate build is claimed.

## Owner runtime validation procedure — NOT_EXECUTED

Run only as the desktop owner in the existing session environment. Do not source
ENV, restart the WM, delete sockets or launch a second daemon. Keep DISPLAY,
XAUTHORITY, WME, WMSE, WINFO and XDG_RUNTIME_DIR from that session. First confirm
that exactly one running Aetherd already matches the installed file:

```sh
cd /home/shum/stow/caelwm
sha256sum -c build/right-margin-20261214-01/installed-review-01/baseline.sha256
trial_daemon_pid=$(pgrep -u "$(id -u)" -x aetherd)
test -n "$trial_daemon_pid" && test "$(printf '%s\n' "$trial_daemon_pid" | wc -l)" -eq 1 || exit 1
cmp "/proc/$trial_daemon_pid/exe" /usr/local/bin/aetherd || exit 1
/usr/local/bin/aether daemon await
```

If identity or readiness fails, stop. Installed-file verification does not prove
running-process identity. A coordinated activation would require separate owner
authorization; no restart command is part of this trial.

Use one disposable, unconstrained test window, obtain its explicit XID (for
example by clicking it with xwininfo), and keep it alive throughout this block.
The following owner-only commands save its identity-bound geometry and exercise
the installed CLI with private margin directories. Live settings are unchanged;
normal WINFO/history applies only to the selected window. The temporary evidence
directory is retained. Tile results can expose client hints or border semantics;
record any mismatch rather than adjusting expected values to fit it.

```sh
read -r -p 'Disposable test window XID: ' trial_winid
export trial_winid
python3 - <<'TRIAL'
import os, pathlib, subprocess, tempfile, time
A = '/usr/local/bin/aether'
wid = os.environ['trial_winid']
assert wid.startswith('0x') and int(wid, 16) > 0
root = pathlib.Path(tempfile.mkdtemp(prefix='caelwm-right-margin-'))
print('Evidence:', root, flush=True)
def run(*args, env=None):
    return subprocess.check_output([A, *args], env=env, text=True).strip()
def geometry():
    return dict(line.split('=', 1) for line in run('window', 'geometry', wid).splitlines())
W = int(run('display', 'width'))
H = int(run('display', 'height'))
T = int(run('screen', 'top'))
B = int(run('screen', 'bottom'))
assert W > 240 and H > T+B
run('state', 'snapshot', wid)
try:
    for L, R in [(60,60), (40,100), (100,40), (120,0), (40,None)]:
        case = root / f'{L}-{R}'
        for key, value in [('left',L), ('right',R), ('grid',0), ('top',T), ('bottom',B)]:
            if value is not None:
                (case/'ui'/('gap_width '+key)/str(value)).mkdir(parents=True)
        (case/'panel').mkdir()
        env = dict(os.environ, WMSE=str(case))
        effectiveR = L if R is None else R
        assert int(run('screen','margin',env=env)) == L
        run('window','tile','1','1',wid,env=env)
        time.sleep(0.2)
        got = {k:int(v) for k,v in geometry().items()}
        expected = dict(X=L,Y=T,WIDTH=W-L-effectiveR,HEIGHT=H-T-B)
        (case/'result.txt').write_text(f'expected={expected}\nobserved={got}\n')
        assert all(got[k] == v for k,v in expected.items()), (case,expected,got)
        print(case.name, 'PASS', got, flush=True)
finally:
    run('state','restore',wid)
    run('window','restore',wid)
TRIAL
```

This tests installed CLI acquisition, absent/zero/equal/asymmetric margins and X11
realization for one-cell tile. It does not test resident daemon policy. For an
interrupted trial, while the same window and identity survive, rollback is:

```sh
/usr/local/bin/aether state restore "$trial_winid"
/usr/local/bin/aether window restore "$trial_winid"
```

Do not restore snapshots across destroyed/reused XIDs or sessions. No executable
rollback is needed: the procedure does not replace executable files. Private
margin directories can be left as evidence. The test window's previous history
is not preserved by this trial; this is why a disposable window is required.

For resident coverage, first verify running-daemon identity above. Use the live
session's existing unequal margins; if they are equal, resident asymmetric-margin
validation remains pending a separately coordinated settings trial. Read the
numeric child directories under "$WMSE/ui/gap_width left" and
"$WMSE/ui/gap_width right"; absent right inherits left, explicit zero is zero.
Do not change those settings as part of these commands. If xterm is available,
create a disposable client whose class matches the owner's current rule:

```sh
command -v xterm || exit 1
xterm -class cpu_watch -name right-margin-runtime -T right-margin-runtime &
```

Click this new window with xwininfo to record its XID and WM_CLASS. After the
rule has run, query that explicit XID:

```sh
read -r -p 'New cpu_watch test window XID: ' resident_winid
/usr/local/bin/aether window geometry "$resident_winid"
/usr/local/bin/aether display width
/usr/local/bin/aether screen top
```

Verify X = root width - live right margin - observed WIDTH, and Y = live top.
Also inspect that this disposable client is Above and in DESK, and record the
resident RULE_APPLIED/FAILED log outcome using the owner's existing daemon log.
The class must be cpu_watch, not merely the instance name. Observe the automatic
placement before issuing any explicit rule command, since an explicit CLI rule
would not establish resident execution. Client resize hints and later application
resizing must be recorded if they affect the observation. Close this disposable
terminal normally to end resident testing; no shared settings or executable files
need restoration. Do not use the owner's real cpu_watch window for this trial.

Broader runtime acceptance (automatic spread parity/capacity, fold/unfold,
explode/unexplode, stacking/focus, lifecycle and durable history) remains pending
owner observation against the design matrix. These bounded commands do not
establish full migration or production acceptance.

## Review outcome and boundaries

PARTIALLY_VERIFIED overall: installed correction and passive preservation are
VERIFIED; live X11/IPC, running-daemon identity and runtime acceptance remain
UNVERIFIED / NOT_EXECUTED. No build, application invocation, installation,
process probe, restart, compiler-setting edit, source edit, network, privileged
host operation or commit occurs in this review. Only this report and fresh local
evidence files are written. Ready for independent review and the gated owner
runtime procedure above.
