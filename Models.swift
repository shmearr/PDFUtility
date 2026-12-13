import Foundation

enum CompressionLevel: CaseIterable {
    case high
    case medium
    case low

    var title: String {
        switch self {
        case .high: return "High compression"
        case .medium: return "Medium compression"
        case .low: return "Low compression"
        }
    }

    var scale: CGFloat {
        switch self {
        case .high: return 0.55
        case .medium: return 0.75
        case .low: return 0.95
        }
    }

    var jpegQuality: CGFloat {
        switch self {
        case .high: return 0.35
        case .medium: return 0.55
        case .low: return 0.75
        }
    }

    var estimatedRatio: Double {
        switch self {
        case .high: return 0.25
        case .medium: return 0.45
        case .low: return 0.70
        }
    }
}

struct SplitPlan {
    let ranges: [ClosedRange<Int>]
}

enum AppError: LocalizedError {
    case cancelled
    case message(String)

    var errorDescription: String? {
        switch self {
        case .cancelled:
            return "Operation cancelled."
        case .message(let message):
            return message
        }
    }
}
