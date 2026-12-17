import std/os
import std/nativesockets
import std/posix
import std/oserrors
import std/strutils
import std/times
import std/re
import std/options

import ../policy/layout_bias
import ../zephyr_errors

const
  ProtocolVersion* = 1'u16
  MaxFrameSize* = 64 * 1024
  MaxClients = 16
  RequestPing = 1'u8
  RequestQueryFocused* = 2'u8
  RequestQueryCurrentGroup* = 3'u8
  RequestQuerySnapshot* = 4'u8
  RequestQueryClientState* = 5'u8
  RequestQueryClientList* = 6'u8
  RequestQueryClientClass* = 7'u8
  RequestWaitClass* = 8'u8
  RequestWaitName* = 9'u8
  RequestQueryClassList* = 10'u8
  RequestQueryNameList* = 11'u8
  RequestAwaitReady* = 12'u8
  RequestQueryLayoutBias* = 14'u8
  RequestSetLayoutBias* = 15'u8
  ResponsePong = 1'u8
  ResponseDaemonReady* = 13'u8
  StatusOk = 0'u8
  StatusError = 1'u8
  ErrorUnsupportedVersion = 1'u8
  ErrorUnknownRequest = 2'u8
  ErrorMalformedRequest = 3'u8
  ErrorFrameTooLarge = 4'u8
  ErrorInternal* = 5'u8
  ErrorNotReady* = 6'u8
  ErrorUnknownClient* = 7'u8
  ErrorMetadataUnavailable* = 8'u8
  ErrorTimeout* = 9'u8
  ResponseWaitClass = 8'u8
  ResponseWaitName = 9'u8

type
  DaemonRequestKind* = enum
    drPing, drQueryFocused, drQueryCurrentGroup, drQuerySnapshot,
      drQueryClientState, drQueryClientList, drQueryClientClass, drWaitClass,
      drWaitName, drQueryClassList, drQueryNameList, drAwaitReady,
      drQueryLayoutBias, drSetLayoutBias

  DaemonRequest* = object
    version*: uint16
    kind*: DaemonRequestKind
    argument*: string
    timeoutMs*: uint32
    includeAll*: bool
    groupNo*: uint32 # Zero means no group filter in the daemon protocol.
    layoutBias*: LayoutBias
    waitExpression: Regex

  DaemonCachedClient* = object
    winid*: string
    group*: uint32
    mapped*: bool
    token*: string
    instanceName*: string
    className*: string
    metadataAvailable*: bool
    title*: string
    titleAvailable*: bool

  WaiterKind = enum
    WaitClass,
    WaitName

  Waiter = object
    deadline: float
    case kind: WaiterKind
    of WaitClass:
      className: string
    of WaitName:
      expression: Regex

  IpcClient = object
    fd: SocketHandle
    input: string
    output: string
    outputOffset: int
    closing: bool
    waiter: Option[Waiter]
    awaitingReady: bool

  IpcServer* = object
    listener*: SocketHandle
    path*: string
    clients: seq[IpcClient]
    initialized: bool
    readinessDemand: bool
    snapshotReady*: bool
    snapshotBody: string
    focused: string
    currentGroup: uint32
    cachedClients: seq[DaemonCachedClient]

proc close*(server: var IpcServer)

proc queueResponse(client: var IpcClient, payload: string)


# Encodes a uint16 as two big-endian bytes.

proc be16(value: uint16): array[2, char] =
  result[0] = char((value shr 8) and 0xff)
  result[1] = char(value and 0xff)


# Reads a uint16 from the first two bytes of a caller-validated buffer.

proc readBe16(value: string): uint16 =
  (uint16(ord(value[0])) shl 8) or uint16(ord(value[1]))


# Encodes a uint32 as four big-endian bytes.

proc be32(value: uint32): array[4, char] =
  result[0] = char((value shr 24) and 0xff)
  result[1] = char((value shr 16) and 0xff)
  result[2] = char((value shr 8) and 0xff)
  result[3] = char(value and 0xff)


# Reads a uint32 from the first four bytes of a caller-validated buffer.

proc readBe32(value: string): uint32 =
  (uint32(ord(value[0])) shl 24) or
  (uint32(ord(value[1])) shl 16) or
  (uint32(ord(value[2])) shl 8) or
  uint32(ord(value[3]))


# Prefixes a daemon payload with its four-byte big-endian length.

proc frame(payload: string): string =
  let size = be32(uint32(payload.len))
  result = newStringOfCap(4 + payload.len)
  for c in size: result.add(c)
  result.add(payload)


# Frames a versioned successful acknowledgement with its response kind.

proc responseOk(kind: uint8): string =
  let version = be16(ProtocolVersion)
  result.add(version[0]); result.add(version[1])
  result.add(char(StatusOk)); result.add(char(kind))
  result = frame(result)


# Reserve capacity, not length, before appending the known payload size (E02).
# The overflow guard preserves the growth path if size + 4 cannot fit in int.
# Framing still constructs an independent string; reservation is not zero-copy.
# Frames a versioned successful response with its kind and body.

proc responseData(kind: uint8, body: string): string =
  if body.len <= high(int) - 4:
    result = newStringOfCap(4 + body.len)
  let version = be16(ProtocolVersion)
  result.add(version[0]); result.add(version[1])
  result.add(char(StatusOk)); result.add(char(kind))
  result.add(body)
  result = frame(result)


# Frames a versioned error code and detail string.

proc responseError(version: uint16, code: uint8, detail: string): string =
  let encodedVersion = be16(version)
  result.add(encodedVersion[0]); result.add(encodedVersion[1])
  result.add(char(StatusError)); result.add(char(code))
  result.add(detail)
  result = frame(result)


# Builds a versioned ping request frame.

proc pingFrame*(): string =
  let version = be16(ProtocolVersion)
  var payload = newStringOfCap(3)
  payload.add(version[0]); payload.add(version[1]); payload.add(char(RequestPing))
  frame(payload)


# Validates request version, kind and payload fields before constructing a daemon request.

proc decodeRequest(payload: string): tuple[request: DaemonRequest, error: string,
    code: uint8] =
  if payload.len < 3:
    return (DaemonRequest(), "request payload is too short", ErrorMalformedRequest)
  let version = readBe16(payload)
  if version != ProtocolVersion:
    return (DaemonRequest(version: version), "unsupported protocol version",
      ErrorUnsupportedVersion)
  if payload.len == 3:
    case uint8(ord(payload[2]))
    of RequestPing:
      result.request = DaemonRequest(version: version, kind: drPing)
      return
    of RequestAwaitReady:
      result.request = DaemonRequest(version: version, kind: drAwaitReady)
      return
    of RequestQueryLayoutBias:
      result.request = DaemonRequest(version: version, kind: drQueryLayoutBias)
      return
    of RequestQueryFocused, RequestQueryCurrentGroup, RequestQuerySnapshot,
      RequestQueryClientList:
      result.request = DaemonRequest(version: version,
        kind: DaemonRequestKind(ord(payload[2]) - int(RequestPing)))
      return
    else:
      return (DaemonRequest(version: version), "unknown request kind",
        ErrorUnknownRequest)
  if payload.len < 5:
    return (DaemonRequest(version: version), "malformed request payload",
      ErrorMalformedRequest)
  let kind = uint8(ord(payload[2]))
  if kind == RequestSetLayoutBias:
    let argumentLength = (uint16(ord(payload[3])) shl 8) or uint16(ord(payload[4]))
    if argumentLength == 0 or payload.len != 5 + int(argumentLength):
      return (DaemonRequest(version: version), "malformed request payload",
        ErrorMalformedRequest)
    try:
      result.request = DaemonRequest(version: version, kind: drSetLayoutBias,
        layoutBias: parseLayoutBias(payload[5 .. ^1]))
    except ZephyrError as error:
      return (DaemonRequest(version: version), error.msg, ErrorMalformedRequest)
    return
  if kind == RequestWaitClass or kind == RequestWaitName:
    let argumentLength = (uint16(ord(payload[3])) shl 8) or uint16(ord(payload[4]))
    if argumentLength == 0 or payload.len != 9 + int(argumentLength):
      return (DaemonRequest(version: version), "malformed request payload",
        ErrorMalformedRequest)
    let timeoutOffset = 5 + int(argumentLength)
    let timeoutMs = (uint32(ord(payload[timeoutOffset])) shl 24) or
      (uint32(ord(payload[timeoutOffset + 1])) shl 16) or
      (uint32(ord(payload[timeoutOffset + 2])) shl 8) or
      uint32(ord(payload[timeoutOffset + 3]))
    if timeoutMs == 0 or timeoutMs > 60000:
      return (DaemonRequest(version: version), "invalid wait timeout",
        ErrorMalformedRequest)
    var expression: Regex
    try:
      expression = re(payload[5 ..< timeoutOffset], {reIgnoreCase})
    except ValueError:
      return (DaemonRequest(version: version), "invalid wait pattern",
        ErrorMalformedRequest)
    result.request = DaemonRequest(version: version,
      kind: if kind == RequestWaitClass: drWaitClass else: drWaitName,
      argument: payload[5 ..< timeoutOffset], timeoutMs: timeoutMs,
      waitExpression: expression)
    return
  if kind == RequestQueryClassList or kind == RequestQueryNameList:
    if payload.len < 7:
      return (DaemonRequest(version: version), "malformed request payload", ErrorMalformedRequest)
    let argumentLength = (uint16(ord(payload[4])) shl 8) or uint16(ord(payload[5]))
    let baseLength = 6 + int(argumentLength)
    if (payload.len != baseLength and payload.len != baseLength + 4) or argumentLength == 0:
      return (DaemonRequest(version: version), "malformed request payload", ErrorMalformedRequest)
    if payload[3].ord != 0 and payload[3].ord != 1:
      return (DaemonRequest(version: version), "malformed request payload", ErrorMalformedRequest)
    result.request = DaemonRequest(version: version,
      kind: if kind == RequestQueryClassList: drQueryClassList else: drQueryNameList,
      includeAll: payload[3].ord == 1,
      argument: payload[6 ..< baseLength])
    if payload.len == baseLength + 4:
      result.request.groupNo = readBe32(payload[baseLength .. ^1])
      if result.request.groupNo == 0:
        return (DaemonRequest(version: version), "invalid group number", ErrorMalformedRequest)
    return
  if kind != RequestQueryClientState and kind != RequestQueryClientClass:
    result.request = DaemonRequest(version: version)
    result.error = "unknown request kind"
    result.code = ErrorUnknownRequest
    return
  let argumentLength = (uint16(ord(payload[3])) shl 8) or uint16(ord(payload[4]))
  if argumentLength == 0 or payload.len != 5 + int(argumentLength):
    return (DaemonRequest(version: version), "malformed request payload",
      ErrorMalformedRequest)
  result.request = DaemonRequest(version: version,
    kind: DaemonRequestKind(ord(kind - RequestPing)),
    argument: payload[5 ..< 5 + int(argumentLength)])


# Answers supported queries from accepted cached state and reports not-ready or unknown clients.

proc cachedResponse(server: IpcServer, request: DaemonRequest): tuple[body: string,
    errorCode: uint8, error: string] =
  if not server.snapshotReady:
    return ("", ErrorNotReady, "daemon snapshot is not ready")
  case uint8(request.kind)
  of RequestQueryFocused - RequestPing:
    if server.focused.len > 0:
      return (server.focused, 0'u8, "")
    return ("ERROR no focused managed window", 0'u8, "")
  of RequestQueryCurrentGroup - RequestPing:
    return ($server.currentGroup, 0'u8, "")
  of RequestQuerySnapshot - RequestPing:
    return (server.snapshotBody, 0'u8, "")
  of RequestQueryClientState - RequestPing:
    for client in server.cachedClients:
      if client.winid == request.argument:
        return ("CLIENT " & client.winid & " " & $client.group & " " &
          (if client.mapped: "1" else: "0") &
          (if client.token.len > 0: " " & client.token else: ""), 0'u8, "")
    return ("", ErrorUnknownClient, "unknown managed window")
  of RequestQueryClientList - RequestPing:
    var body = newStringOfCap(server.cachedClients.len * 80)
    for client in server.cachedClients:
      body.add("CLIENT " & client.winid & " " & $client.group & " " &
        (if client.mapped: "1" else: "0") &
        (if client.token.len > 0: " " & client.token else: "") & "\n")
    return (body, 0'u8, "")
  of RequestQueryClientClass - RequestPing:
    for client in server.cachedClients:
      if client.winid == request.argument:
        if not client.metadataAvailable:
          return ("", ErrorMetadataUnavailable, "WM_CLASS unavailable")
        return (client.className, 0'u8, "")
    return ("", ErrorUnknownClient, "unknown managed window")
  else:
    return ("", ErrorUnknownRequest, "unknown request kind")


# Collects mapped clients whose available cached class exactly matches the pattern.

proc matchingClassClients(clients: seq[DaemonCachedClient], pattern: string): seq[string] =
  for client in clients:
    if client.mapped and client.metadataAvailable and client.className == pattern:
      result.add(client.winid)


# Collects mapped clients whose available cached title matches the compiled expression.

proc matchingNameClients(clients: seq[DaemonCachedClient],
    expression: Regex): seq[string] =
  for client in clients:
    if client.mapped and client.titleAvailable and client.title.match(expression):
      result.add(client.winid)


# Filters cached clients by mapped/all scope, optional group and class or title selector.

proc filteredClients(clients: seq[DaemonCachedClient], byName, includeAll: bool,
    pattern: string, groupNo: uint32): seq[string] =
  if byName:
    let expression = re(pattern, {reIgnoreCase})
    for client in clients:
      if (includeAll or client.mapped) and
          (groupNo == 0 or client.group == groupNo) and
          client.titleAvailable and client.title.match(expression):
        result.add(client.winid)
  else:
    for client in clients:
      if (includeAll or client.mapped) and
          (groupNo == 0 or client.group == groupNo) and
          client.metadataAvailable and client.className == pattern:
        result.add(client.winid)


# Queues a class/name wait response when cached clients contain a matching mapped window.

proc queueWaitResult(client: var IpcClient, waiter: Waiter,
    clients: seq[DaemonCachedClient]) =
  let matches = case waiter.kind
    of WaitClass: matchingClassClients(clients, waiter.className)
    of WaitName: matchingNameClients(clients, waiter.expression)
  if matches.len > 0:
    queueResponse(client, responseData(
      if waiter.kind == WaitName: ResponseWaitName else: ResponseWaitClass,
      matches.join("\n")))


# Queues timeout errors or currently matching cached results for pending waiters.

proc serviceWaiters(server: var IpcServer) =
  let now = epochTime()
  for client in server.clients.mitems:
    if client.waiter.isSome:
      let waiter = client.waiter.get
      if now >= waiter.deadline:
        queueResponse(client, responseError(ProtocolVersion, ErrorTimeout,
          "window await timed out"))
      else:
        queueWaitResult(client, waiter, server.cachedClients)


# Closes an IPC client descriptor and removes its connection state.

proc closeClient(server: var IpcServer, index: int) =
  if server.clients[index].fd != osInvalidSocket:
    close(server.clients[index].fd)
  server.clients.delete(index)


# Replaces pending output, marks the client for closing and clears readiness and wait state.

proc queueResponse(client: var IpcClient, payload: string) =
  client.output = payload
  client.outputOffset = 0
  client.closing = true
  client.waiter = none(Waiter)
  client.awaitingReady = false


# Consumes complete bounded request frames and queues replies or pending waits.
# Returns false when the client should be disconnected.

proc processInput(server: var IpcServer, client: var IpcClient): bool =
  if client.input.len > 4 + MaxFrameSize:
    queueResponse(client, responseError(ProtocolVersion, ErrorFrameTooLarge,
      "frame exceeds limit"))
    return true
  while client.input.len >= 4:
    let length = readBe32(client.input[0 .. 3])
    if length == 0 or length > MaxFrameSize:
      queueResponse(client, responseError(ProtocolVersion, ErrorFrameTooLarge,
        "frame exceeds limit"))
      return true
    if client.input.len < 4 + int(length):
      return true
    let payload = client.input[4 ..< 4 + int(length)]
    let consumed = 4 + int(length)
    if consumed == client.input.len:
      client.input.setLen(0)
    else:
      client.input = client.input[consumed .. ^1]
    let decoded = decodeRequest(payload)
    if decoded.error.len > 0:
      queueResponse(client, responseError(decoded.request.version,
        decoded.code, decoded.error))
      return true
    case decoded.request.kind
    of drPing:
      queueResponse(client, responseOk(ResponsePong))
    of drQueryLayoutBias, drSetLayoutBias:
      # Policy state is independent of WM observation/readiness. No layout or
      # X11 operation is performed by either request.
      if localBias().isNone:
        queueResponse(client, responseError(ProtocolVersion, ErrorInternal,
          "layout bias: resident policy is not initialized"))
      else:
        if decoded.request.kind == drSetLayoutBias:
          setResidentBias(decoded.request.layoutBias)
        queueResponse(client, responseData(
          if decoded.request.kind == drSetLayoutBias: RequestSetLayoutBias
          else: RequestQueryLayoutBias, $localBias().get))
    of drAwaitReady:
      client.awaitingReady = true
      server.readinessDemand = true
    of drQueryFocused, drQueryCurrentGroup, drQuerySnapshot, drQueryClientState,
        drQueryClientList, drQueryClientClass:
      let cached = server.cachedResponse(decoded.request)
      if cached.errorCode != 0:
        queueResponse(client, responseError(ProtocolVersion, cached.errorCode,
          cached.error))
      elif cached.body.len + 4 > MaxFrameSize:
        queueResponse(client, responseError(ProtocolVersion, ErrorFrameTooLarge,
          "response exceeds limit"))
      else:
        queueResponse(client, responseData(uint8(ord(decoded.request.kind) + 1),
          cached.body))
    of drQueryClassList, drQueryNameList:
      if not server.snapshotReady:
        queueResponse(client, responseError(ProtocolVersion, ErrorNotReady,
          "daemon snapshot is not ready"))
      else:
        let values = filteredClients(server.cachedClients,
          decoded.request.kind == drQueryNameList, decoded.request.includeAll,
          decoded.request.argument, decoded.request.groupNo)
        queueResponse(client, responseData(uint8(ord(decoded.request.kind) + 1),
          values.join("\n")))
    of drWaitClass:
      if not server.snapshotReady:
        queueResponse(client, responseError(ProtocolVersion, ErrorNotReady,
          "daemon snapshot is not ready"))
      else:
        let matches = matchingClassClients(server.cachedClients, decoded.request.argument)
        if matches.len > 0:
          queueResponse(client, responseData(ResponseWaitClass, matches.join("\n")))
        else:
          client.waiter = some(Waiter(
            kind: WaitClass,
            className: decoded.request.argument,
            deadline: epochTime() + float(decoded.request.timeoutMs) / 1000.0
          ))
    of drWaitName:
      if not server.snapshotReady:
        queueResponse(client, responseError(ProtocolVersion, ErrorNotReady,
          "daemon snapshot is not ready"))
      else:
        let matches = matchingNameClients(server.cachedClients,
          decoded.request.waitExpression)
        if matches.len > 0:
          queueResponse(client, responseData(ResponseWaitName, matches.join("\n")))
        else:
          client.waiter = some(Waiter(
            kind: WaitName,
            expression: decoded.request.waitExpression,
            deadline: epochTime() + float(decoded.request.timeoutMs) / 1000.0
          ))
    return true
  true


# Replaces accepted snapshot and client cache state, marks it available and services waiters.

proc cacheSnapshot*(server: var IpcServer, body, focused: string,
    currentGroup: uint32, clients: seq[DaemonCachedClient]) =
  server.snapshotBody = body
  server.focused = focused
  server.currentGroup = currentGroup
  server.cachedClients = clients
  server.snapshotReady = true
  serviceWaiters(server)


# Clears accepted snapshot state and fails pending waiters with not-ready responses.

proc invalidateCache*(server: var IpcServer) =
  server.snapshotReady = false
  server.snapshotBody = ""
  server.focused = ""
  server.currentGroup = 0
  server.cachedClients.setLen(0)
  for client in server.clients.mitems:
    if client.waiter.isSome:
      queueResponse(client, responseError(ProtocolVersion, ErrorNotReady,
        "daemon snapshot is not ready"))


# Reuses available metadata only for an exact match of XID and accepted identity token.

proc cachedMetadata*(server: IpcServer, winid, token: string,
    instanceName, className: var string): bool =
  for client in server.cachedClients:
    if client.winid == winid and client.token == token and client.metadataAvailable:
      instanceName = client.instanceName
      className = client.className
      return true
  false


# Recognizes EAGAIN and EINTR as retryable nonblocking socket errors.

proc retryableSocketError(): bool =
  osLastError().cint in [EAGAIN, EINTR]


# Resolves the daemon listener path beneath XDG_RUNTIME_DIR or WME.

proc socketPath*(): string =
  let runtime = getEnv("XDG_RUNTIME_DIR")
  if runtime.len == 0:
    let wme = getEnv("WME")
    if wme.len == 0:
      return ""
    return wme / "zephyrd.sock"
  runtime / "zephyr" / "zephyrd.sock"


# Creates the socket parent if needed and rejects missing paths or writable shared parents.

proc ensureParent(path: string) =
  let parent = splitFile(path).dir
  if parent.len == 0:
    quit("zephyrd IPC: invalid socket path")
  if not dirExists(parent):
    createDir(parent)
  let permissions = getFilePermissions(parent)
  if fpGroupWrite in permissions or fpOthersWrite in permissions:
    quit("zephyrd IPC: unsafe socket parent permissions")


# Reports whether a temporary Unix socket can connect to the existing endpoint.

proc probe(path: string): bool =
  let fd = createNativeSocket(AF_UNIX, SOCK_STREAM, 0)
  if fd == osInvalidSocket:
    return false
  defer: close(fd)
  var address = makeUnixAddr(path)
  connect(fd, cast[ptr SockAddr](addr address), sizeof(address).SockLen) == 0


# Uses lstat to detect an existing socket-path entry, including symlinks.

proc socketPathExists(path: string): bool =
  var info: Stat
  lstat(path.cstring, info) == 0


# Initializes the listener, refusing an active endpoint and removing a stale socket-path entry.

proc open*(server: var IpcServer, path = socketPath()): bool =
  if server.initialized:
    server.close()
  if path.len == 0:
    return false
  ensureParent(path)
  if socketPathExists(path):
    if probe(path):
      quit("zephyrd IPC: another daemon is serving " & path)
    removeFile(path)
    stderr.writeLine("IPC_SOCKET_STALE_REMOVED " & path)

  let fd = createNativeSocket(AF_UNIX, SOCK_STREAM, 0)
  if fd == osInvalidSocket:
    return false
  var address = makeUnixAddr(path)
  if bindAddr(fd, cast[ptr SockAddr](addr address), sizeof(address).SockLen) < 0 or
      nativesockets.listen(fd, MaxClients.cint) < 0:
    close(fd)
    return false
  setBlocking(fd, false)
  setFilePermissions(path, {fpUserRead, fpUserWrite})
  server.listener = fd
  server.path = path
  server.clients = @[]
  server.initialized = true
  true


# Closes listener and client descriptors and removes the initialized server's socket entry.

proc close*(server: var IpcServer) =
  if not server.initialized:
    return
  for client in server.clients:
    close(client.fd)
  server.clients.setLen(0)
  if server.listener != osInvalidSocket:
    close(server.listener)
    server.listener = osInvalidSocket
  if server.path.len > 0 and socketPathExists(server.path):
    removeFile(server.path)
  server.path = ""
  server.initialized = false


# Returns the listener descriptor for polling.

proc descriptor*(server: IpcServer): cint = cint(server.listener)


# Consumes the coalesced demand from newly received readiness requests.

proc takeReadinessDemand*(server: var IpcServer): bool =
  result = server.readinessDemand
  server.readinessDemand = false


# Reports whether a fresh observation still has readiness clients to complete.

proc hasReadinessWaiters*(server: IpcServer): bool =
  for client in server.clients:
    if client.awaitingReady:
      return true


# Queues point-in-time success after fresh observation, reconciliation and history installation.

proc markReady*(server: var IpcServer) =
  for client in server.clients.mitems:
    if client.awaitingReady:
      queueResponse(client, responseOk(ResponseDaemonReady))


# Services ready IPC descriptors and returns whether the supplied invalidation descriptor is ready.

proc service*(server: var IpcServer, invalidationFd: cint): bool =
  serviceWaiters(server)
  var descriptors = newSeq[TPollfd](1 + server.clients.len)
  descriptors[0] = TPollfd(fd: cint(server.listener), events: POLLIN, revents: 0)
  for index, client in server.clients:
    descriptors[index + 1] = TPollfd(
      fd: cint(client.fd),
      events: (if client.output.len > client.outputOffset: POLLOUT else: POLLIN),
      revents: 0)
  var watched = descriptors
  if invalidationFd >= 0:
    watched = newSeq[TPollfd](descriptors.len + 1)
    watched[0] = TPollfd(fd: invalidationFd, events: POLLIN, revents: 0)
    for index, descriptor in descriptors:
      watched[index + 1] = descriptor
  # The timeout lets the next turn service waiter deadlines even without I/O.
  # Ready descriptors wake poll immediately; 250 ms is not an IPC delay (E05A).
  let count = poll(addr watched[0], watched.len.Tnfds, 250)
  if count <= 0:
    return false
  var offset = if invalidationFd >= 0: 1 else: 0
  result = invalidationFd >= 0 and watched[0].revents != 0
  let polledClients = server.clients.len
  if watched[offset].revents != 0:
    let accepted = accept(server.listener)
    if accepted[0] != osInvalidSocket:
      if server.clients.len >= MaxClients:
        close(accepted[0])
      else:
        setBlocking(accepted[0], false)
        server.clients.add(IpcClient(fd: accepted[0], input: "", output: "",
          outputOffset: 0, closing: false))
  offset.inc
  var index = polledClients - 1
  while index >= 0:
    if index >= server.clients.len:
      dec index
      continue
    let event = watched[offset + index].revents
    var remove = (event and (POLLERR or POLLHUP or POLLNVAL)) != 0
    if not remove and (event and POLLIN) != 0:
      var buffer = newString(4096)
      let readCount = posix.read(cint(server.clients[index].fd), addr buffer[0], buffer.len)
      if readCount < 0 and not retryableSocketError():
        remove = true
      elif readCount == 0:
        remove = true
      elif readCount > 0:
        buffer.setLen(readCount)
        server.clients[index].input.add(buffer)
        discard processInput(server, server.clients[index])
    if not remove and (event and POLLOUT) != 0 and
        server.clients[index].outputOffset < server.clients[index].output.len:
      let remaining = server.clients[index].output.len - server.clients[index].outputOffset
      let wrote = posix.write(cint(server.clients[index].fd),
        unsafeAddr server.clients[index].output[server.clients[index].outputOffset], remaining)
      if wrote < 0 and not retryableSocketError():
        remove = true
      elif wrote > 0:
        server.clients[index].outputOffset += wrote
    if not remove and server.clients[index].closing and
        server.clients[index].outputOffset >= server.clients[index].output.len:
      remove = true
    if remove:
      server.closeClient(index)
    dec index
