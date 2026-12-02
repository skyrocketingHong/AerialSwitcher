import Foundation

enum FailureMessage: Equatable {
    case text(String)
    case one(String, String)
    case two(String, String, String)

    @MainActor var localized: String {
        switch self {
        case .text(let key): tr(key)
        case .one(let format, let arg): tr(format, tr(arg))
        case .two(let format, let first, let second): tr(format, first, tr(second))
        }
    }
}
