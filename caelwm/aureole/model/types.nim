## X-free identities and startup state used by the authoritative model.

import std/options

# Distinct IDs retain their scalar representation while preventing accidental mixing.
# Borrowed equality below reuses the scalar operation without a stored type tag
# (E07); this representation property does not make every helper call free.
type
  WindowId* = distinct uint32
  ClientId* = distinct uint64
  ClientGeneration* = distinct uint64
  RawGroup* = distinct uint32

  WindowLayer* = enum
    wlNormal, wlAbove, wlOverlay

  EwmhStateAtom* = enum
    esaAbove, esaFullscreen, esaMaximizedVert, esaMaximizedHorz, esaUnknown

  StackPriority* = enum
    spNormal, spAbove, spZoomed, spOverlay

  StackingLayerSnapshot* = object
    window*, decoration*: WindowId
    layer*: WindowLayer
    maxed*, monocled*: bool

  Geometry* = object
    x*, y*: int32
    width*, height*: uint32

  ResizeHints* = object
    minWidth*, minHeight*: uint32
    widthIncrement*, heightIncrement*: uint32

  PointerOperation* = enum
    poNone, poMove, poResizeSide, poResizeCorner

  PointerAllowMode* = enum
    pamSyncPointer, pamReplayPointer

  PointerInteraction* = object
    operation*: PointerOperation
    clientId*: ClientId
    startX*, startY*: int16
    startGeometry*: Geometry
    handle*: uint8
    button*: uint8
    active*: bool

  ProcessEpoch* = object
    hi*: uint64
    lo*: uint64

  ClientToken* = object
    epoch*: ProcessEpoch
    generation*: ClientGeneration

  WmStateValue* = enum
    wsvAbsent,
    wsvNormal,
    wsvIconic,
    wsvWithdrawn,
    wsvOther

  # This record contains only value fields: copying it needs no ORC retain/release
  # of heap owners. Its size and Option materialization still matter (E07).
  ClientState* = object
    id*: ClientId
    window*: WindowId
    token*: ClientToken
    mapped*: bool
    group*: RawGroup
    startupWmState*: WmStateValue
    decoration*: Option[WindowId]
    runtimeManaged*: bool
    groupMapPending*: bool
    groupUnmapPending*: bool
    # Retains group suppression across UnmapNotify until restoration is confirmed.
    groupSuppressed*: bool
    # Tracks submitted individual hide/map intent until server notification or map failure.
    hideRequested*: bool
    mapRequested*: bool
    geometry*: Geometry
    origGeometry*: Geometry
    resizeHints*: ResizeHints
    maxed*, hmaxed*, vmaxed*, monocled*: bool
    layer*: WindowLayer
    layerExplicit*: bool
    setByUser*: bool

const NullGroup* = RawGroup(0xffffffff'u32)

proc `==`*(a, b: WindowId): bool {.borrow.}
proc `==`*(a, b: ClientId): bool {.borrow.}
proc `==`*(a, b: ClientGeneration): bool {.borrow.}
proc `==`*(a, b: RawGroup): bool {.borrow.}


# In checked builds even an inline scalar conversion can retain diagnostic-frame
# work; caller visibility and compiler optimization determine what survives (E07).
# Returns the identifier's underlying unsigned representation at the protocol boundary.

proc raw*(id: WindowId): uint32 {.inline.} = uint32(id)


# Returns the identifier's underlying unsigned representation at the protocol boundary.

proc raw*(id: ClientId): uint64 {.inline.} = uint64(id)


# Returns the identifier's underlying unsigned representation at the protocol boundary.

proc raw*(generation: ClientGeneration): uint64 {.inline.} = uint64(generation)


# Returns the identifier's underlying unsigned representation at the protocol boundary.

proc raw*(group: RawGroup): uint32 {.inline.} = uint32(group)


# Narrows the client's horizontal coordinate to the signed X11 geometry field.

proc x*(client: ClientState): int16 {.inline.} = int16(client.geometry.x)


# Narrows the client's vertical coordinate to the signed X11 geometry field.

proc y*(client: ClientState): int16 {.inline.} = int16(client.geometry.y)


# Narrows the client's width to the unsigned X11 geometry field.

proc width*(client: ClientState): uint16 {.inline.} = uint16(client.geometry.width)


# Narrows the client's height to the unsigned X11 geometry field.

proc height*(client: ClientState): uint16 {.inline.} = uint16(client.geometry.height)
