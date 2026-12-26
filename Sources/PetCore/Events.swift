/// Things that happen to the pet from outside. Produced by the system monitor
/// and the command line, consumed by `PetModel.handle`.
public enum PetEvent: String, Equatable, CaseIterable {
    case lowBattery, batteryOK, charging
    case userIdle, userActive
    case breakDue
    case buildSucceeded, buildFailed
    case gitCommit, gitPush, gitMerge
    case claudeStart, claudeWaiting, claudeDone
}
