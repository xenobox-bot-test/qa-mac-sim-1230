import ActivityKit
import AppIntents

struct ProbeAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var step: Int
    }
}

struct CountIntent: AppIntent {
    static let title: LocalizedStringResource = "Count Once"

    func perform() async throws -> some IntentResult {
        let defaults = UserDefaults.standard
        defaults.set(defaults.integer(forKey: "count") + 1, forKey: "count")
        return .result()
    }
}
