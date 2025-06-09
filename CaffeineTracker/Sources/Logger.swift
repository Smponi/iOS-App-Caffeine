import Foundation
import OSLog

@available(iOS 14.0, *)
struct AppLogger {
    private static let subsystem = Bundle.main.bundleIdentifier!

    // MARK: - Log Categories
    static let general = OSLog(subsystem: subsystem, category: "general")
    static let database = OSLog(subsystem: subsystem, category: "database")
    static let haptics = OSLog(subsystem: subsystem, category: "haptics")
    static let viewCycle = OSLog(subsystem: subsystem, category: "viewcycle")
    static let appIntents = OSLog(subsystem: subsystem, category: "appintents")
    static let home = OSLog(subsystem: subsystem, category: "home")
    static let settings = OSLog(subsystem: subsystem, category: "settings")
    static let onboarding = OSLog(subsystem: subsystem, category: "onboarding")
    static let notifications = OSLog(subsystem: subsystem, category: "notifications")

    // MARK: - Log Functions
    static func log(category: OSLog, level: OSLogType, message: String) {
        os_log("%@", log: category, type: level, message)
    }

    static func debug(category: OSLog = general, _ message: String) {
        log(category: category, level: .debug, message: message)
    }

    static func info(category: OSLog = general, _ message: String) {
        log(category: category, level: .info, message: message)
    }

    static func error(category: OSLog = general, _ message: String) {
        log(category: category, level: .error, message: message)
    }

    static func fault(category: OSLog = general, _ message: String) {
        log(category: category, level: .fault, message: message)
    }
} 