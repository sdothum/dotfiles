# CaelWM

CaelWM's consolidated Nim components are:

| Component | Entrypoint | Role |
| --- | --- | --- |
| aureole | aureole/aureole.nim | X11 window manager |
| borealis | borealis/borealis.nim | Command-line client |
| aether | aether/aether.nim | Controller |
| aetherd | aether/aetherd.nim | Controller daemon |

Build unprivileged with `make`, then install the four executables and manual
pages under `/usr/local` with `sudo make install`. Installation copies already-built
artifacts and never invokes the compiler. It does not install configuration or
activate a session. See [BUILDING.md](BUILDING.md) for dependencies, variable
overrides, staged installation, cleanup and uninstall instructions. Preserve
existing build evidence when changing toolchains; choose a fresh BUILD_DIR.

Current production baseline (2026-12-13): all four commands resolve to
`/usr/local/bin`, and their installed executable files match
`build/{aureole,borealis,aether,aetherd}`. The owner confirms running Aureole
and Aetherd match their installed executable hashes. Passive file identity is
verified separately from that owner-confirmed process identity.

SP01I tile/spread semantics and Q01 Aureole O2 are permanently adopted.
Q02 LTO is not adopted. The owner's uncommitted `cpu_watch` `.layer(Above)`
change remains preserved. See [the current baseline and margin design](RIGHT_MARGIN_DESIGN.md)
for revision, exact hashes, geometry findings and proposed regression cases.
This documentation review performs no builds, runtime tests or activation.

The production build consumes only aureole/, borealis/ and aether/, including
their local native bridges. shared/ is empty; no consolidation into it is needed.
experiments/, kernel-transfer artifacts and Stage 22 reports are preserved
historical material, outside the build.

The Aureole configuration resides at
`/home/shum/stow/aureole/.config/aureole`; the prepared session integration is
`config/aureole-session.sh`. Earlier statements that Aureole is inactive or
awaiting first installation describe historical preparation, not the confirmed
current deployment. Current selector contents and display-helper definitions
were not re-probed. Do not source ENV in the running session: it reinitializes
the runtime state tree. See [BUILDING.md](BUILDING.md) for build/install mechanics.

Protocol atoms, schemas, opcodes, daemon endpoint names, trace keys, internal
zephyr_errors and C bridge symbols remain compatible. The Aureole rc basename is
aureolerc under the aureole configuration directory. Its startup module, session
helper and configuration callers use that name; Cirrus retains cirrusrc. The new daemon retains
the legacy endpoint formula, so old/new controller daemons must not serve the
same endpoint concurrently. The startup fragment checks for prior-session
WM/controller processes and delegates socket probing to the existing daemon.

Historical provenance: the original corrected candidate SHA-256 was
71916b09ef11a45d8ea3f9a554f093729db43526c0c148efceb067eee3241c93 and its
59-file source identity was
a4db277542cc74bb11ce2318540af9eb621a2e3498e6391b7025c3f5e98f979b.
These describe preserved original artifacts, not the renamed tree, this build
or the running desktop. Historical manifests and licenses remain unchanged.
