import std/[os, posix]

proc flock(fd, operation: cint): cint {.importc, cdecl, header: "<sys/file.h>".}
var lockExclusive {.importc: "LOCK_EX", header: "<sys/file.h>".}: cint


# Serializes fresh observations and explicit group operations on the stable GROUP directory.
# The directory is synchronization only; no group state or lock file is introduced.

proc lockGroupActivity*(): cint =
  let root = getEnv("GROUP")
  if root.len == 0:
    raise newException(IOError, "group activity: GROUP is unset")
  createDir(root)
  result = posix.open(root.cstring, O_RDONLY or O_CLOEXEC)
  if result < 0:
    raiseOSError(osLastError())
  if flock(result, lockExclusive) != 0:
    let error = osLastError()
    discard posix.close(result)
    raiseOSError(error)


# Releases directory exclusion and closes its process-local descriptor.

proc unlockGroupActivity*(descriptor: cint) =
  discard posix.close(descriptor)
