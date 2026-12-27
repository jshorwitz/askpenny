import EventKit
import Foundation

enum SportsSource: String, Codable, CaseIterable, Identifiable, Sendable {
    case playMetrics = "PlayMetrics"
    case gameChanger = "GameChanger"
    case teamSnap = "TeamSnap"
    case parentSquare = "ParentSquare"
    case appleCalendar = "Apple Calendar"

    var id: String { rawValue }

    var logoAsset: String? {
        switch self {
        case .playMetrics: "playmetrics"
        case .gameChanger: "gamechanger"
        case .teamSnap: "teamsnap"
        case .parentSquare: "parentsquare"
        case .appleCalendar: nil
        }
    }

    static func detect(from calendarTitle: String, summary: String = "") -> SportsSource {
        let hay = "\(calendarTitle) \(summary)".lowercased()
        if hay.contains("playmetrics") || hay.contains("soccer") { return .playMetrics }
        if hay.contains("gamechanger") || hay.contains("gc ") || hay.contains("baseball") || hay.contains("hoops") || hay.contains("basketball") { return .gameChanger }
        if hay.contains("teamsnap") || hay.contains("swim") { return .teamSnap }
        if hay.contains("parentsquare") || hay.contains("school") || hay.contains("pta") { return .parentSquare }
        return .appleCalendar
    }
}

struct FamilyCalendarEvent: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let startDate: Date
    let location: String
    let source: SportsSource
    let isDeadline: Bool

    var dayShort: String {
        startDate.formatted(.dateTime.weekday(.abbreviated)).uppercased()
    }

    var dayNumber: String {
        startDate.formatted(.dateTime.day())
    }

    var timeLabel: String {
        startDate.formatted(date: .omitted, time: .shortened)
    }
}

/// Real Apple EventKit calendar reader + native iCal (.ics / webcal://) parser.
/// Pulls PlayMetrics, GameChanger, TeamSnap & ParentSquare with ZERO email access.
final class CalendarSyncService: @unchecked Sendable {
    private let eventStore = EKEventStore()

    var authorizationStatus: EKAuthorizationStatus {
        EKEventStore.authorizationStatus(for: .event)
    }

    func requestAndSyncAppleCalendar(daysAhead: Int = 21) async throws -> (events: [FamilyCalendarEvent], detectedSources: Set<SportsSource>) {
        let granted = try await eventStore.requestFullAccessToEvents()
        guard granted else {
            throw NSError(domain: "PennyCalendar", code: 1, userInfo: [NSLocalizedDescriptionKey: "Calendar access was not granted."])
        }

        let start = Calendar.current.startOfDay(for: Date())
        let end = Calendar.current.date(byAdding: .day, value: daysAhead, to: start) ?? start.addingTimeInterval(86400 * 14)
        let calendars = eventStore.calendars(for: .event)
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: calendars)
        let ekEvents = eventStore.events(matching: predicate).sorted { $0.startDate < $1.startDate }

        var detected: Set<SportsSource> = [.appleCalendar]
        for cal in calendars {
            let src = SportsSource.detect(from: cal.title)
            if src != .appleCalendar { detected.insert(src) }
        }

        let mapped: [FamilyCalendarEvent] = ekEvents.prefix(20).map { ev in
            let src = SportsSource.detect(from: ev.calendar.title, summary: ev.title ?? "")
            if src != .appleCalendar { detected.insert(src) }
            return FamilyCalendarEvent(
                id: ev.eventIdentifier ?? UUID().uuidString,
                title: ev.title ?? "Family Event",
                startDate: ev.startDate,
                location: (ev.location ?? "").isEmpty ? ev.calendar.title : (ev.location ?? ""),
                source: src,
                isDeadline: false
            )
        }
        return (mapped, detected)
    }

    /// Fetches and parses a real webcal:// or https:// .ics subscription feed (PlayMetrics, GameChanger, TeamSnap, ParentSquare).
    func fetchICSFeed(rawURLString: String, hintSource: SportsSource? = nil) async throws -> [FamilyCalendarEvent] {
        let normalized = rawURLString
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "webcal://", with: "https://", options: [.caseInsensitive, .anchored])
        guard let url = URL(string: normalized), url.scheme == "https" || url.scheme == "http" else {
            throw NSError(domain: "PennyCalendar", code: 2, userInfo: [NSLocalizedDescriptionKey: "Enter a valid webcal:// or https:// calendar link."])
        }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let text = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "PennyCalendar", code: 3, userInfo: [NSLocalizedDescriptionKey: "Could not download .ics feed."])
        }
        return Self.parseICS(text, fallbackSource: hintSource ?? SportsSource.detect(from: normalized))
    }

    static func parseICS(_ icsText: String, fallbackSource: SportsSource) -> [FamilyCalendarEvent] {
        // Unfold RFC 5545 folded lines (CRLF + space/tab)
        let unfolded = icsText
            .replacingOccurrences(of: "\r\n ", with: "")
            .replacingOccurrences(of: "\r\n\t", with: "")
            .replacingOccurrences(of: "\n ", with: "")
            .replacingOccurrences(of: "\n\t", with: "")

        let lines = unfolded.components(separatedBy: .newlines)
        var events: [FamilyCalendarEvent] = []
        var inEvent = false
        var summary = ""
        var location = ""
        var uid = ""
        var dtStart: Date?

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line == "BEGIN:VEVENT" {
                inEvent = true
                summary = ""
                location = ""
                uid = ""
                dtStart = nil
                continue
            }
            if line == "END:VEVENT" {
                if inEvent, let date = dtStart, !summary.isEmpty {
                    let src = fallbackSource == .appleCalendar ? SportsSource.detect(from: summary) : fallbackSource
                    events.append(
                        FamilyCalendarEvent(
                            id: uid.isEmpty ? "\(summary)-\(date.timeIntervalSince1970)" : uid,
                            title: summary.replacingOccurrences(of: "\\,", with: ","),
                            startDate: date,
                            location: location.isEmpty ? src.rawValue : location.replacingOccurrences(of: "\\,", with: ","),
                            source: src,
                            isDeadline: false
                        )
                    )
                }
                inEvent = false
                continue
            }
            guard inEvent else { continue }
            if line.hasPrefix("SUMMARY:") {
                summary = String(line.dropFirst("SUMMARY:".count))
            } else if line.hasPrefix("LOCATION:") {
                location = String(line.dropFirst("LOCATION:".count))
            } else if line.hasPrefix("UID:") {
                uid = String(line.dropFirst("UID:".count))
            } else if line.hasPrefix("DTSTART") {
                if let colon = line.firstIndex(of: ":") {
                    let val = String(line[line.index(after: colon)...])
                    dtStart = parseICSDate(val)
                }
            }
        }
        return events.sorted { $0.startDate < $1.startDate }
    }

    static func parseICSDate(_ raw: String) -> Date? {
        let clean = raw.trimmingCharacters(in: .whitespaces)
        let fmts = ["yyyyMMdd'T'HHmmss'Z'", "yyyyMMdd'T'HHmmss", "yyyyMMdd"]
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        for f in fmts {
            df.dateFormat = f
            df.timeZone = f.hasSuffix("'Z'") ? TimeZone(secondsFromGMT: 0) : TimeZone.current
            if let d = df.date(from: clean) { return d }
        }
        return nil
    }
}
