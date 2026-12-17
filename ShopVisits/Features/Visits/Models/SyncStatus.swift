enum SyncStatus {
    case waiting, sending, retrying, synced

    var text: String {
        switch self {
        case .waiting: "Waiting to sync"
        case .sending: "Syncing…"
        case .retrying: "Not synced, will retry"
        case .synced: "Synced"
        }
    }

    var systemImage: String {
        switch self {
        case .waiting: "clock"
        case .sending: "arrow.triangle.2.circlepath"
        case .retrying: "exclamationmark.arrow.circlepath"
        case .synced: "checkmark.circle.fill"
        }
    }

    var tone: StatusBadge.Tone {
        switch self {
        case .waiting, .sending: .neutral
        case .retrying: .warning
        case .synced: .success
        }
    }
}
