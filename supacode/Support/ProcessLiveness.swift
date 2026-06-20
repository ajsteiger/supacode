import Darwin

nonisolated enum ProcessLiveness {
  static func isAlive(_ pid: pid_t) -> Bool {
    guard pid > 0 else { return false }
    errno = 0
    let result = kill(pid, 0)
    return isAlive(probeResult: result, errnoCode: errno)
  }

  static func isAlive(probeResult: Int32, errnoCode: Int32) -> Bool {
    probeResult == 0 || errnoCode == EPERM
  }
}
