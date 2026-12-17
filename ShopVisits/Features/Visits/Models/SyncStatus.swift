enum SyncStatus {
    case waiting, sending, retrying, sendingPhotos, synced

    var text: String {
        switch self {
        case .waiting: "Waiting to sync"
        case .sending: "Syncing…"
        case .retrying: "Not synced, will retry"
        case .sendingPhotos: "Photos waiting to upload"
        case .synced: "Synced"
        }
    }

    var systemImage: String {
        switch self {
        case .waiting: "clock"
        case .sending: "arrow.triangle.2.circlepath"
        case .retrying: "exclamationmark.arrow.circlepath"
        case .sendingPhotos: "photo"
        case .synced: "checkmark.circle.fill"
        }
    }

    var tone: StatusBadge.Tone {
        switch self {
        case .waiting, .sending, .sendingPhotos: .neutral
        case .retrying: .warning
        case .synced: .success
        }
    }
}
