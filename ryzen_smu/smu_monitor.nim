
import std/[os, strformat, strutils, times]

const
  smuRoot = "/sys/kernel/ryzen_smu_drv"
  expectedVersion = 0x540004'u32
  expectedSize = 0x8BC

proc readU32(data: string, offset: int): uint32 =
  if offset < 0 or offset + 4 > data.len:
    raise newException(ValueError, "PM table offset out of range")

  result = uint32(ord(data[offset])) or
    (uint32(ord(data[offset + 1])) shl 8) or
    (uint32(ord(data[offset + 2])) shl 16) or
    (uint32(ord(data[offset + 3])) shl 24)

proc readF32(data: string, offset: int): float =
  let bits = readU32(data, offset)
  var value: float32
  copyMem(addr value, unsafeAddr bits, sizeof(value))
  result = float(value)

proc validateTable() =
  let versionData = readFile(smuRoot / "pm_table_version")
  if versionData.len != 4:
    raise newException(ValueError, "Invalid PM table version length")

  let version = readU32(versionData, 0)
  if version != expectedVersion:
    raise newException(ValueError,
      fmt"Unsupported PM table version: 0x{version:08X}")

  let sizeData = readFile(smuRoot / "pm_table_size")
  if sizeData.len != 8:
    raise newException(ValueError, "Invalid PM table size length")

  let size = uint64(readU32(sizeData, 0)) or
    (uint64(readU32(sizeData, 4)) shl 32)

  if size != uint64(expectedSize):
    raise newException(ValueError,
      fmt"Unexpected PM table size: {size}")

proc sample() =
  let pm = readFile(smuRoot / "pm_table")
  if pm.len != expectedSize:
    raise newException(ValueError,
      fmt"Short PM table read: {pm.len} bytes")

  let
    pptLimit = readF32(pm, 0x008)
    pptActual = readF32(pm, 0x00C)
    tdcLimit = readF32(pm, 0x020)
    tdcActual = readF32(pm, 0x024)
    tempLimit = readF32(pm, 0x028)
    tempActual = readF32(pm, 0x02C)

  if pptLimit <= 0 or tdcLimit <= 0 or tempLimit <= 0:
    raise newException(ValueError, "Invalid PM table limits")

  let timestamp = now().format("HH:mm:ss")

  echo fmt"{timestamp}  " &
     fmt"PPT {pptActual:6.1f}/{pptLimit:.0f} W " &
     fmt"({pptActual / pptLimit * 100:5.1f}%)  " &
     fmt"TDC {tdcActual:6.1f}/{tdcLimit:.0f} A " &
     fmt"({tdcActual / tdcLimit * 100:5.1f}%)  " &
     fmt"Temp {tempActual:5.1f}/{tempLimit:.0f} C"

when isMainModule:
  try:
    validateTable()

    var interval = 2
    if paramCount() > 0:
      interval = parseInt(paramStr(1))
      if interval < 1:
        raise newException(ValueError,
          "Interval must be at least 1 second")

    while true:
      sample()
      sleep(interval * 1000)

  except CatchableError as e:
    stderr.writeLine("smu-monitor: " & e.msg)
    quit(1)

