import Foundation

/// One meeting occurrence `md skip` told the daemon to leave alone: no alarms,
/// no Meet tab, no joining. Only that occurrence; the rest of a series is not.
struct SkippedMeeting: Equatable {
    var title: String
    var start: Date

    init(title: String, start: Date) {
        self.title = title
        self.start = start
    }

    init(_ meeting: Meeting) {
        self.init(title: meeting.title, start: meeting.start)
    }

    /// Matches `Meeting.key`, which the scheduler's actions carry.
    var key: String { Meeting(title: title, start: start, invitation: .attending, source: "skip list").key }
}

/// The meeting a scheduler action is about.
extension Action {
    var meeting: Meeting {
        switch self {
        case .alarm(let meeting, _), .openTab(let meeting), .ensureJoined(let meeting): return meeting
        }
    }
}

/// Splits `actions` into those to perform and those for skipped meetings.
func partitionSkipped(_ actions: [Action], skipped: [SkippedMeeting]) -> (perform: [Action], skip: [Action]) {
    let keys = Set(skipped.map(\.key))
    return (actions.filter { !keys.contains($0.meeting.key) }, actions.filter { keys.contains($0.meeting.key) })
}

/// What `md skip` offers: the meetings in `meetings` not skipped already.
func skipCandidates(_ meetings: [Meeting], skipped: [SkippedMeeting]) -> [Meeting] {
    let keys = Set(skipped.map(\.key))
    return meetings.filter { !keys.contains($0.key) }
}

/// Drops entries for meetings that started over a day before `now`, so the
/// skip list doesn't grow forever.
func pruneSkipList(_ skipped: [SkippedMeeting], now: Date) -> [SkippedMeeting] {
    skipped.filter { $0.start > now - 86400 }
}

/// The skip list file: one `<start, Unix seconds>\t<title>` line per meeting.
func parseSkipList(_ text: String) -> [SkippedMeeting] {
    text.split(separator: "\n").compactMap { line in
        let fields = line.split(separator: "\t", maxSplits: 1)
        guard fields.count == 2, let seconds = Int(fields[0]) else { return nil }
        return SkippedMeeting(title: String(fields[1]), start: Date(timeIntervalSince1970: TimeInterval(seconds)))
    }
}

func formatSkipList(_ skipped: [SkippedMeeting]) -> String {
    skipped.map { "\(Int($0.start.timeIntervalSince1970))\t\($0.title.replacingOccurrences(of: "\n", with: " "))\n" }.joined()
}
