import std/options
import std/re
import std/sequtils
import std/strutils
import ../zephyr_errors

import cliargs
import compat
import types
import native_ipc as ipc
import daemon_client

#
# Queries
#


# Returns the focused XID from native WM IPC.

proc focusedWinid*(): string =
  ipc.focused()


# Reads a client's group from daemon state, returning false for failed or malformed replies.

proc tryWmGroup*(winid: string, group: var uint32): bool =
  let reply = queryDaemon(RequestQueryClientState, winid)
  if not reply.ok:
    return false
  let fields = reply.body.splitWhitespace()
  if fields.len < 4 or fields[0] != "CLIENT" or fields[1] != winid:
    return false

  try:
    let value = parseUInt(fields[2])
    if value > uint64(high(uint32)):
      return false
    group = value.uint32
    result = true
  except ValueError:
    return false


# Returns a client's daemon-observed group or raises when it is unavailable.

proc wmGroup*(winid: string): uint32 =
  if not tryWmGroup(winid, result):
    raiseZephyrError("window_query wm group: invalid or unavailable group for " & winid)

type WmGroupEntry* = tuple[
  winid: string,
  group: uint32
]

type ClientToken* = object
  value: string


# lent borrows the stored string at the return boundary for synchronous append;
# the token must remain alive and unchanged through that use. Public `$` still
# returns an owner for callers that retain the text (E03/E03A).
# Returns nonempty token text, rejecting uninitialized client tokens with ValueError.

proc tokenValue(token: ClientToken): lent string =
  if token.value.len == 0:
    raise newException(ValueError, "empty client token")
  token.value


# Rejects a token whose stored text is empty.

proc validateClientToken*(token: ClientToken) =
  discard token.tokenValue


# Returns validated nonempty client-token text.

proc `$`*(token: ClientToken): string = token.tokenValue


# Scan characters directly instead of owning temporary substrings. The returned
# token still owns its text independently of later input mutation (E04A).
# Validates the lowercase epoch:generation grammar and rejects generation zero.

proc parseClientToken*(value: string): ClientToken =
  if value.len != 49 or value[32] != ':':
    raise newException(ValueError, "invalid client token " & value)
  var nonzeroGeneration = false
  for index, digit in value:
    if index == 32: continue
    if digit notin {'0'..'9', 'a'..'f'}:
      raise newException(ValueError, "invalid client token " & value)
    if index > 32 and digit != '0': nonzeroGeneration = true
  if not nonzeroGeneration:
    raise newException(ValueError, "invalid client token " & value)
  result.value = value

type WmClientState* = object
  winid*: string
  group*: uint32
  mapped*: bool
  token*: Option[ClientToken]

type WmSnapshot* = object
  focused*: Option[string]
  currentGroup*: uint32
  clients*: seq[WmClientState]

const NullGroup* = high(uint32)


# Tests authoritative managed membership, including individually hidden clients.

proc hasGroupClients*(snapshot: WmSnapshot, group: uint32): bool =
  for client in snapshot.clients:
    if client.group == group:
      return true

type StackGeometryEntry* = object
  winid*: string
  geometry*: Geometry


# Parses a decimal uint32 snapshot field and raises a field-specific ValueError on failure.

proc parseSnapshotUInt(value: string, field: string): uint32 =
  if value.len == 0 or value.anyIt(it notin {'0'..'9'}):
    raise newException(ValueError, "invalid " & field & " " & value)
  try:
    let parsed = parseUInt(value)
    if parsed > uint64(high(uint32)):
      raise newException(ValueError, "invalid " & field & " " & value)
    result = parsed.uint32
  except ValueError:
    raise newException(ValueError, "invalid " & field & " " & value)


# Validates an eight-digit hexadecimal snapshot XID and normalizes its case.

proc parseSnapshotWinid(value: string): string =
  if not value.match(re(r"^0x[0-9a-fA-F]{8}$")):
    raise newException(ValueError, "invalid winid " & value)
  value.toLowerAscii()


# Parses version 1 or 2 snapshots and validates record uniqueness and focus/group consistency.
# Ignores one final newline while rejecting malformed or incomplete records.

proc parseWmSnapshotChecked*(output: string): WmSnapshot =
  var lines = output.splitLines()
  # WM replies are line-oriented and conventionally end with one newline.
  # Ignore that terminator, while retaining strict rejection of empty records
  # anywhere else in the response.
  if lines.len > 0 and lines[^1].len == 0:
    lines.setLen(lines.len - 1)
  if lines.len == 0 or (lines[0] != "SNAPSHOT 1" and lines[0] != "SNAPSHOT 2"):
    raise newException(ValueError, "invalid header")
  let version2 = lines[0] == "SNAPSHOT 2"

  var gotFocused = false
  var gotCurrent = false
  result.focused = none(string)
  for index in 1 ..< lines.len:
    let line = lines[index]
    let fields = line.split(' ')
    if fields.len == 0 or fields[0] == "":
      raise newException(ValueError, "malformed record " & line)
    case fields[0]
    of "FOCUSED":
      if gotFocused or fields.len != 2:
        raise newException(ValueError, "malformed FOCUSED record")
      gotFocused = true
      if fields[1] == "NONE":
        result.focused = none(string)
      else:
        result.focused = some(parseSnapshotWinid(fields[1]))
    of "CURRENT":
      if gotCurrent or fields.len != 2:
        raise newException(ValueError, "malformed CURRENT record")
      gotCurrent = true
      result.currentGroup = parseSnapshotUInt(fields[1], "group")
    of "CLIENT":
      if (version2 and fields.len != 5) or (not version2 and fields.len != 4):
        raise newException(ValueError, "malformed CLIENT record")
      let winid = parseSnapshotWinid(fields[1])
      for client in result.clients:
        if client.winid == winid:
          raise newException(ValueError, "duplicate winid " & winid)
      let group = parseSnapshotUInt(fields[2], "group")
      if fields[3] != "0" and fields[3] != "1":
        raise newException(ValueError, "invalid mapped flag " & fields[3])
      result.clients.add(WmClientState(
        winid: winid,
        group: group,
        mapped: fields[3] == "1",
        token: if version2: some(parseClientToken(fields[4])) else: none(ClientToken)
      ))
    else:
      raise newException(ValueError, "unknown record " & fields[0])

  if not gotFocused or not gotCurrent:
    raise newException(ValueError, "incomplete snapshot")
  if result.focused.isNone:
    if result.currentGroup != NullGroup:
      raise newException(ValueError, "current group without focus")
  else:
    let focusedWinid = result.focused.get()
    var found = false
    var focusedGroup: uint32
    for client in result.clients:
      if client.winid == focusedWinid:
        if found:
          raise newException(ValueError, "duplicate focused winid " & focusedWinid)
        found = true
        focusedGroup = client.group
    if not found:
      raise newException(ValueError, "focused winid absent from clients")
    if result.currentGroup != focusedGroup:
      raise newException(ValueError, "focused/current group mismatch")


# Parses a snapshot and translates ValueError into the public controller diagnostic.

proc parseWmSnapshot*(output: string): WmSnapshot =
  try:
    result = parseWmSnapshotChecked(output)
  except ValueError as error:
    raiseZephyrError("window snapshot: " & error.msg)


# Projects daemon-cached snapshot clients into window/group pairs.

proc wmGroups*(): seq[WmGroupEntry] =
  let reply = queryDaemon(RequestQuerySnapshot)
  if not reply.ok:
    raiseZephyrError("window_query wm groups: " & reply.error)
  let snapshot = parseWmSnapshot(reply.body)
  for client in snapshot.clients:
    result.add((client.winid, client.group))


# Requests a fresh snapshot from native WM IPC and parses the validated reply body.

proc wmSnapshot*(): WmSnapshot =
  let reply = ipc.snapshot()
  if reply.status != 0:
    raiseZephyrError("window_query wm snapshot failed: " & reply.error)
  result = parseWmSnapshot(reply.output)


# Requests and parses the daemon's cached snapshot, raising on daemon query failure.

proc cachedWmSnapshot*(): WmSnapshot =
  let reply = queryDaemon(RequestQuerySnapshot)
  if not reply.ok:
    raiseZephyrError("window_query wm snapshot failed: " & reply.error)
  result = parseWmSnapshot(reply.body)


# Returns a known client's optional token from a fresh snapshot and rejects unknown windows.

proc clientToken*(winid: string): Option[ClientToken] =
  let snapshot = wmSnapshot()
  for client in snapshot.clients:
    if client.winid == winid:
      return client.token
  raiseZephyrError("window_query client token: unknown window " & winid)


# Requires an identity-bearing client token from a fresh WM snapshot.

proc requireClientToken*(winid: string): ClientToken =
  let token = clientToken(winid)
  if token.isNone:
    raiseZephyrError("window_query client token: identity unavailable for " & winid)
  token.get


# Fetches and parses a fresh native snapshot, converting transport and parse failures to false.

proc tryWmSnapshot*(snapshot: var WmSnapshot): bool =
  try:
    let reply = ipc.snapshot()
    if reply.status != 0:
      return false
    snapshot = parseWmSnapshotChecked(reply.output)
    result = true
  except CatchableError:
    result = false


# Returns an observed token, or none when snapshot acquisition or client lookup fails.

proc tryClientToken*(winid: string): Option[ClientToken] =
  var snapshot: WmSnapshot
  if not tryWmSnapshot(snapshot):
    return none(ClientToken)
  for client in snapshot.clients:
    if client.winid == winid:
      return client.token


# Append rows into one output owner to avoid row and decimal-string temporaries.
# int64 represents every uint32 group without sign changes; add copies borrowed
# token bytes synchronously into the output (E02B/E03A).
# Serializes snapshot records, selecting version 2 only for uniformly token-bearing clients.

proc serializeWmSnapshot*(snapshot: WmSnapshot): string =
  let focused =
    if snapshot.focused.isSome: snapshot.focused.get()
    else: "NONE"
  let version2 = snapshot.clients.anyIt(it.token.isSome)
  if version2 and snapshot.clients.anyIt(it.token.isNone):
    raise newException(ValueError, "mixed token-bearing and tokenless snapshot")
  result = (if version2: "SNAPSHOT 2\n" else: "SNAPSHOT 1\n") & "FOCUSED " & focused & "\nCURRENT " &
    $snapshot.currentGroup & "\n"
  for client in snapshot.clients:
    result.add("CLIENT ")
    result.add(client.winid)
    result.add(' ')
    result.addInt(int64(client.group))
    result.add(' ')
    result.add(if client.mapped: '1' else: '0')
    if version2:
      result.add(' ')
      result.add(tokenValue(client.token.get))
    result.add('\n')


# Requires a nonempty class name from the daemon's client-class query.

proc classname*(winid: string): string =
  let reply = queryDaemonClientClass(winid)
  if not reply.ok:
    raiseZephyrError("window_query classname: " & reply.error)
  if reply.body.len == 0:
    raiseZephyrError("window_query classname: empty WM_CLASS")
  reply.body


# Parses x, y, width and height assignments and rejects missing or malformed geometry fields.

proc parseGeometryBody*(output: string): Geometry =
  # proc fail(error: string) =
  #   raiseZephyrError("window_query geometry: " & error)

  var
    gotX = false
    gotY = false
    gotWidth = false
    gotHeight = false

  for line in output.splitLines():
    let parts = line.split('=', maxsplit = 1)

    if parts.len != 2:
      raiseZephyrError("invalid window geometry " & line)

    let value = parseInt(parts[1])

    case parts[0]
    of "X":
      result.x = value
      gotX = true
    of "Y":
      result.y = value
      gotY = true
    of "WIDTH":
      result.width = value
      gotWidth = true
    of "HEIGHT":
      result.height = value
      gotHeight = true
    else:
      raiseZephyrError("unknown window geometry field " & parts[0])

  if not (gotX and gotY and gotWidth and gotHeight):
    raiseZephyrError("incomplete window geometry")


# Resolves an optional window target and parses its native geometry into controller values.

proc geometry*(winid: string = ""): Geometry =
  let a = parseArguments("window geometry", (if winid.len == 0: @[] else: @[winid]), [ArgWinid])
  let body = if a.winid.len == 0: ipc.geometry()
    else: ipc.geometry(ipc.windowId(a.winid))
  parseGeometryBody(body)


# Validates CLI geometry arguments and returns the native geometry reply text.

proc geometry*(args: seq[string]): string =
  requireArgs("window geometry", args, 0, 1)
  let a = parseArguments("window geometry", args, [ArgWinid])
  if a.winid.len == 0: ipc.geometry()
  else: ipc.geometry(ipc.windowId(a.winid))


# Returns stack reply lines for an explicit target or the currently focused window.

proc stack*(winid: string = ""): seq[string] =
  if winid.len == 0: ipc.stack().splitLines()
  else: ipc.stack(ipc.windowId(winid)).splitLines()


# Validates ordered XID/geometry records and converts their coordinates and dimensions.

proc parseStackGeometries*(output: string): seq[StackGeometryEntry] =
  if output.len == 0:
    return
  for line in output.splitLines():
    let fields = line.splitWhitespace()
    if fields.len != 5:
      raiseZephyrError("window_query stack geometries: malformed record " & line)
    let id = parseArguments("window stack-geometries", @[fields[0]], [ArgWinid]).winid
    var x, y, width, height: int
    try:
      x = parseInt(fields[1])
      y = parseInt(fields[2])
      width = parseInt(fields[3])
      height = parseInt(fields[4])
    except ValueError:
      raiseZephyrError("window_query stack geometries: malformed geometry " & line)
    if x < low(int16) or x > high(int16) or y < low(int16) or y > high(int16) or
        width < 0 or width > int(high(uint16)) or
        height < 0 or height > int(high(uint16)):
      raiseZephyrError("window_query stack geometries: invalid geometry " & line)
    for entry in result:
      if entry.winid == id:
        raiseZephyrError("window_query stack geometries: duplicate winid " & id)
    result.add(StackGeometryEntry(
      winid: id,
      geometry: Geometry(x: x, y: y, width: width, height: height)
    ))


# Resolves the optional target and parses its ordered native stack geometry reply.

proc stackGeometries*(winid: string = ""): seq[StackGeometryEntry] =
  let a = parseArguments("window stack-geometries", (if winid.len == 0: @[] else: @[winid]), [ArgWinid])
  let body = if a.winid.len == 0: ipc.stackGeometries()
    else: ipc.stackGeometries(ipc.windowId(a.winid))
  parseStackGeometries(body)


# Delegates an unchecked-identity geometry body to acknowledged native WM IPC.

proc applyGeometriesBody*(body: string) =
  ipc.applyGeometries(body)


# Delegates an identity-bearing checked geometry body to acknowledged native WM IPC.

proc applyGeometriesCheckedBody*(body: string) =
  ipc.applyGeometriesChecked(body)
