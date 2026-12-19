import CaffeineModel
import Foundation

/// Sentences shared by the app, the widgets and the Live Activity. English source strings,
/// translations in BeanlineKit's `Localizable.xcstrings`.
public enum Copy {
    /// "15:50" / "3:50 PM"
    public static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    public static func sentence(for headline: NowStatus.Headline) -> String {
        switch headline {
        case .overLimit(let total, let limit):
            String(localized: "Today \(total) mg – more than your limit of \(limit).", bundle: .beanlineKit, comment: "Status sentence when over the daily limit")
        case .morningQuestion:
            String(localized: "Good morning. How are you feeling?", bundle: .beanlineKit, comment: "Status sentence in the morning, followed by Tired · Okay · Rested")
        case .inSleepZone:
            String(localized: "You’re in the sleep zone. Sleep well.", bundle: .beanlineKit, comment: "Evening status sentence when caffeine is below the sleep threshold")
        case .sleepZoneBeforeBedtime(let start):
            String(localized: "Sleep zone from \(time(start)) – in time for bed.", bundle: .beanlineKit, comment: "Evening status sentence; the time is when the sleep zone starts")
        case .sleepZoneAfterBedtime(let start):
            String(localized: "Sleep zone from \(time(start)) – a little after your bedtime.", bundle: .beanlineKit, comment: "Evening status sentence; the time is when the sleep zone starts")
        case .sleepZoneAndDeadline(let start, let deadline):
            String(localized: "Sleep zone from \(time(start)). One more espresso works until \(time(deadline)).", bundle: .beanlineKit, comment: "Daytime status sentence: sleep zone start, then the latest time for one more espresso")
        case .sleepZoneNoMoreCaffeine(let start):
            String(localized: "Sleep zone from \(time(start)). That’s enough caffeine for today.", bundle: .beanlineKit, comment: "Daytime status sentence when no more caffeine fits before bedtime")
        case .deadlineOnly(let deadline):
            String(localized: "One more espresso works until \(time(deadline)).", bundle: .beanlineKit, comment: "Daytime status sentence when already in the sleep zone")
        case .noMoreCaffeine:
            String(localized: "That’s enough caffeine for today.", bundle: .beanlineKit, comment: "Status sentence when no more caffeine fits before bedtime")
        case .sleepZoneNotInSight:
            String(localized: "The sleep zone isn’t in sight today.", bundle: .beanlineKit, comment: "Status sentence when caffeine stays above the sleep threshold for 48 hours")
        }
    }

    public static var caffeineInYou: String {
        String(localized: "Caffeine in you", bundle: .beanlineKit, comment: "Label above the current caffeine level")
    }

    public static var mgInYou: String {
        String(localized: "mg in you", bundle: .beanlineKit, comment: "Unit after the level, e.g. '118 mg in you'")
    }

    public static func pending(_ milligrams: Int) -> String {
        String(localized: "+\(milligrams) incoming", bundle: .beanlineKit, comment: "Caffeine still being absorbed, shown next to the level")
    }

    public static var sleepZone: String {
        String(localized: "Sleep zone", bundle: .beanlineKit, comment: "Label of the sleep zone band on the line")
    }

    public static func sleepZone(from date: Date) -> String {
        String(localized: "Sleep zone from \(time(date))", bundle: .beanlineKit, comment: "When the sleep zone starts")
    }

    public static var sleepZoneFrom: String {
        String(localized: "Sleep zone from", bundle: .beanlineKit, comment: "Label above a time in widgets, e.g. 'Sleep zone from' / '20:20'")
    }

    public static var inSleepZone: String {
        String(localized: "In the sleep zone", bundle: .beanlineKit, comment: "Short status in widgets when below the sleep threshold")
    }

    public static func todayTotal(_ milligrams: Int) -> String {
        String(localized: "\(milligrams) mg today", bundle: .beanlineKit, comment: "Total consumed today")
    }

    public static var espressoUntil: String {
        String(localized: "Espresso works until", bundle: .beanlineKit, comment: "Dynamic Island: label before the deadline time")
    }

    /// VoiceOver summary of a day's line.
    public static func lineSummary(level: Int, peak: Int, sleepZoneStart: Date?, isInSleepZone: Bool) -> String {
        let zone: String
        if isInSleepZone {
            zone = String(localized: "You’re in the sleep zone.", bundle: .beanlineKit, comment: "VoiceOver line summary, part")
        } else if let sleepZoneStart {
            zone = String(localized: "Sleep zone from \(time(sleepZoneStart)).", bundle: .beanlineKit, comment: "VoiceOver line summary, part")
        } else {
            zone = ""
        }
        let main = String(localized: "Caffeine today: now \(level) milligrams, peak \(peak) milligrams.", bundle: .beanlineKit, comment: "VoiceOver summary of the caffeine line")
        return zone.isEmpty ? main : main + " " + zone
    }
}
