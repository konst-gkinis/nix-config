import Foundation

/// One line of `md upcoming`: a meeting plus what the listing highlights.
struct UpcomingRow: Equatable {
    var meeting: Meeting
    /// `md skip` told the daemon to leave this occurrence alone.
    var skipped: Bool
    /// Starts within `soonWithin` of now (or has just started).
    var soon: Bool
}

func upcomingRows(
    _ meetings: [Meeting], skipped: [SkippedMeeting], now: Date, soonWithin: TimeInterval = 15 * 60
) -> [UpcomingRow] {
    let keys = Set(skipped.map(\.key))
    return meetings.map { meeting in
        UpcomingRow(meeting: meeting, skipped: keys.contains(meeting.key), soon: meeting.start <= now + soonWithin)
    }
}
