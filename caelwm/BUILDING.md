# Build and system-wide installation

## Owner-confirmed baseline — 2026-12-13; build policy updated by E06B

All four CaelWM commands resolve to /usr/local/bin. Installed
aureole, borealis, aether and aetherd match their respective local build/ artifacts
by passive SHA-256 comparison. The owner confirms the running Aureole and Aetherd
hashes match their installed executables; no process probe was performed here.

SP01I and Q01 Aureole O2 are permanently adopted. E06B permanently adopts
Aureole-only LTO after E06 qualification and the owner-accepted E06A runtime trial.
Q02 remains historical context. Borealis, Aether and Aetherd retain non-LTO recipes.
See [E06B completion](experiments/nim-efficiency/E06B/REPORT.md) for the new local
build identities; this adoption does not install or activate those executables.
The owner's uncommitted cpu_watch .layer(Above) source change is preserved.
[RIGHT_MARGIN_DESIGN.md](RIGHT_MARGIN_DESIGN.md) records the source revision,
exact executable identities and the proposed independent-margin correction.

The installed/running identities above describe the earlier owner-confirmed
baseline. E06B performs a fresh local production build and focused offline
regressions, documented in its completion report. Installation and activation
remain separate, owner-controlled operations.

## Build

Run from /home/shum/stow/caelwm. Installation and activation are separate
operations. Use the existing Nim 2.x toolchain and component flags; do not add
test defines, change the memory manager or invoke the C repository's install
target. The observed installed compiler is Nim 2.4.2, replacing the historically
documented 2.2.12. Its boot release/danger switches describe the compiler itself;
no danger flag was added to these programs.

```sh
/usr/lib/nim/bin/nim --version
/usr/lib/nim/bin/nim check --hints:off --path:aureole --nimcache:build-review/nimcache/check-aureole aureole/aureole.nim
/usr/lib/nim/bin/nim check --hints:off --path:borealis --nimcache:build-review/nimcache/check-borealis borealis/borealis.nim
/usr/lib/nim/bin/nim check --hints:off --path:aether --nimcache:build-review/nimcache/check-aether aether/aether.nim
/usr/lib/nim/bin/nim check --hints:off --path:aether --nimcache:build-review/nimcache/check-aetherd aether/aetherd.nim
make all BUILD_DIR=build-review NIM=/usr/lib/nim/bin/nim
dash -n config/aureole-session.sh
dash -n config/xinitrc.aureole
```

Choose a fresh, unused project-local BUILD_DIR/cache for a clean rebuild;
build-review above is an example, not permission to overwrite an existing directory.
Preserve build-finalization and other retained evidence builds. The current Makefile
retains Q01's --passC:-O2 for ordinary Aureole compilation (no release/test define)
and adds --passC:-flto --passL:-flto exclusively to Aureole, including its C bridges.
Borealis uses release, noSignalHandler and clientVersion=0.5.2; both controllers
use release. LegacyVersion=0.5.2 remains the WM define. Preserve the existing ORC
configuration. No memory-manager change is part of E06B. Aureole LTO retains
the serial-LTRANS warning and higher link-time cost documented in E06/E06A.
The owner reports flawless normal use and deliberate WM exercise, plus three
consecutive successful cold reboots with a 100 ms autostart delay. START01 visual
staggering is separate; START02 remains deferred. Retained E06A candidate and
known-good non-LTO rollback executables remain available beneath
experiments/nim-efficiency/E06A/bin/.

Dependencies: Nim/stdlib and a C compiler; XCB/X11 development headers; libxcb,
xcb-render, xcb-randr and xcb-keysyms for Aureole; libxcb for Borealis and the
controllers; libc/POSIX regex for the local selector bridge; PCRE dynamically
loaded by controller std/re. libpcre.so and libpcre.so.1 are present on this host.
No third-party Nim package or historical experiment is a build input.
Native compile pragmas retain aureole/runtime/selector_regex.c and
aureole/x11/randr_bridge.c. Do not add original C WM translation units.

The earlier finalization results and build-finalization/ logs describe historical
artifacts. Current installed identities are recorded in RIGHT_MARGIN_DESIGN.md.
A successful build does not establish runtime equivalence or running-process identity.

## System-wide installation

Build as your normal user, then copy only the completed artifacts as root:

```sh
cd /home/shum/stow/caelwm
make
sudo make install
```

`make` defaults to `all` and builds `build/{aureole,borealis,aether,aetherd}`.
The existing component compiler flags and memory-manager defaults are retained;
the Aureole startup module remains `startup/aureolerc.nim` and the default
configuration basename remains `aureolerc`.

`install` has no build prerequisites. It checks all four executable inputs and
four manual sources before making destination directories, then installs binaries
with mode 0755 and manuals with mode 0644. Missing inputs cause failure with an
instruction to build unprivileged; even stale sources do not trigger compilation
during installation. Run `make` before every install. If changing toolchain,
VERSION or compiler settings, use a fresh BUILD_DIR or clean the selected build
first. No network/package fetch, executable invocation or manual-index update is
part of installation.

Defaults and overrides:

```make
PREFIX ?= /usr/local
DESTDIR ?=
BINDIR ?= $(PREFIX)/bin
MANDIR ?= $(PREFIX)/share/man
```

Executables go to `$(DESTDIR)$(BINDIR)/NAME`; manuals go to
`$(DESTDIR)$(MANDIR)/man1/NAME.1`, for exactly the four CaelWM names. MANDIR
names the manual root, not its man1 child. `NIM`, `VERSION`, `BUILD_DIR`,
`CACHE_DIR` and `INSTALL` can also be overridden. Use the same BUILD_DIR for
build and installation, and repeat installation path overrides for uninstall:

```sh
make BUILD_DIR=build-local
sudo make BUILD_DIR=build-local PREFIX=/opt/caelwm install
```

Installation replaces existing files at the eight CaelWM destination paths.
It does not install compatibility aliases, user configuration, persistent session
settings, X session files, `.xinitrc` or `.windowmanager`. Original Cirrus,
Sirocco, Zephyr and Zephyrd names and manuals are outside these rules.
Installation does not change PATH or session selection. The owner confirms the
current four command paths resolve to /usr/local/bin; old ~/.local/bin preparation
paths do not describe the current command resolution. Future activation remains
a separate owner operation.

### Staged installation (unprivileged)

Use a fresh private staging root rather than reusing a fixed directory:

```sh
make
caelwm_stage=$(mktemp -d /tmp/caelwm-install-test.XXXXXXXX)
make DESTDIR="$caelwm_stage" install
find "$caelwm_stage" -type f -print
```

The tree contains `usr/local/bin/{aureole,borealis,aether,aetherd}` and
`usr/local/share/man/man1/{aureole,borealis,aether,aetherd}.1`. Verify contents
with `cmp` against build outputs/manual sources and modes with `stat`; for
manual lookup use `man -M "$caelwm_stage/usr/local/share/man" NAME`.
Never execute the staged WM or daemon as an installation check.

To verify that install never tries to compile, repeat it with an unusable compiler:

```sh
make DESTDIR="$caelwm_stage" NIM=/nonexistent/caelwm-nim install
```

Remove only the staged owned files, then the empty directories created above:

```sh
make DESTDIR="$caelwm_stage" uninstall
rmdir "$caelwm_stage/usr/local/bin" "$caelwm_stage/usr/local/share/man/man1"
rmdir "$caelwm_stage/usr/local/share/man" "$caelwm_stage/usr/local/share"
rmdir "$caelwm_stage/usr/local" "$caelwm_stage/usr" "$caelwm_stage"
```

### Clean and uninstall

`make clean` removes the four outputs from the selected BUILD_DIR and their four
component cache directories under CACHE_DIR. It does not recursively remove the
build root, verification logs, other caches, source manuals, historical builds or
installed files. Select only the build/cache directory you intend to clean;
source-tree roots and obvious unsafe paths are rejected. Keep historical evidence
builds intact. For example, `make BUILD_DIR=build-local clean` cleans that build.

For the owner to remove a real default installation:

```sh
sudo make uninstall
```

The uninstall recipe names exactly the same four executable and four manual
paths and uses no recursive deletion. It retains shared directories, configuration
and every original legacy name. With custom PREFIX/BINDIR/MANDIR/DESTDIR, repeat
the same values used to install. It does not track later replacement of those
owned paths; review them before uninstalling. This assignment does not execute
privileged installation or uninstallation.

## Configuration and historical preparation

The current Aureole rc basename is aureolerc; the source module is
aureole/startup/aureolerc.nim. Configuration resides at
/home/shum/stow/aureole/.config/aureole, with session integration in
config/aureole-session.sh. Aether uses the shared ENV/settings convention and
~/.session/aureole; transient XID-bound state is separate.

Earlier versions of this document recorded initial ~/.local/bin installation,
an inactive configuration, a Cirrus selector and a missing tvover definition.
Those observations and first-switchover instructions are historical. They do not
override the confirmed system-wide installation and running Aureole/Aetherd baseline.
Current selector/helper details and retained legacy installations were not re-probed
by this review; no new claim about their contents or readiness is made.

The former first-install hash block and selector/rollback commands have been
removed from this current procedure because they name earlier artifacts and session
assumptions. Historical qualification reports, evidence packages and recovery
generations are unchanged. Any future deployment or rollback requires its own
current identities and explicit operational scope. Do not replay stale XID-bound
runtime state into a new session.

The independent right-margin correction is currently a design only.
See RIGHT_MARGIN_DESIGN.md for the shared calculation, unchanged SP01I semantics,
numerical regressions and unresolved owner decisions. No geometry source change
or new runtime/deployment authorization follows from that design.
