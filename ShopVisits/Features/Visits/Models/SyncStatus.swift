enum SyncStatus {
    case waiting, sending, retrying, refused, sendingPhotos, synced

    var text: String {
        switch self {
        case .waiting: "Waiting to sync"
        case .sending: "Syncing…"
        case .retrying: "Not synced, will retry"
        case .refused: "Refused by the server, needs fixing"
        case .sendingPhotos: "Photos waiting to upload"
        case .synced: "Synced"
        }
    }

    var systemImage: String {
        switch self {
        case .waiting: "clock"
        case .sending: "arrow.triangle.2.circlepath"
        case .retrying: "exclamationmark.arrow.circlepath"
        case .refused: "exclamationmark.triangle.fill"
        case .sendingPhotos: "photo"
        case .synced: "checkmark.circle.fill"
        }
    }

    var tone: StatusBadge.Tone {
        switch self {
        case .waiting, .sending, .sendingPhotos: .neutral
        case .retrying, .refused: .warning
        case .synced: .success
        }
    }
}
