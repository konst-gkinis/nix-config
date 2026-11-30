import Foundation

/// The internal command behind `md upcoming`: a header and one tab-separated
/// row per meeting in the next `hours`, with ANSI colours in the cells, which
/// the wrapper lays out with `gum table` (gum drops the colours when not on a
/// terminal). Nothing on stdout when there are no meetings.
func upcomingCommand(_ args: [String]) -> Never {
    logToStderr = true
    let hours = args.dropFirst().first.flatMap(Double.init) ?? 12
    let now = Date()
    let meetings = collectMeetings(makeSources(), from: now, to: now + hours * 3600)
    if meetings.isEmpty {
        FileHandle.standardError.write(Data("No meetings in the next \(Int(hours)) h.\n".utf8))
        exit(0)
    }
    print(["Skip", "When", "Meeting", "Meet link"].joined(separator: "\t"))
    for row in upcomingRows(meetings, skipped: SkipList.load(), now: now) {
        print(cells(row).joined(separator: "\t"))
    }
    exit(0)
}

private let whenFormat: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "EEE HH:mm"
    return f
}()

private func cells(_ row: UpcomingRow) -> [String] {
    let meeting = row.meeting
    let title = meeting.title.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\t", with: " ")
    let when = whenFormat.string(from: meeting.start)
    let link = meeting.meetURL?.absoluteString
    if row.skipped {
        return [style("skipped", .bold, .yellow), style(when, .faint), style(title, .faint, .strikethrough),
                style(link ?? "-", .faint)]
    }
    let unanswered = meeting.invitation == .unanswered
    return [
        style("", .plain),
        row.soon ? style(when, .bold, .green) : style(when, .bold),
        unanswered ? style(title, .cyan) + " " + style("(not answered)", .faint, .italic) : style(title, .plain),
        link.map { style($0, .blue) } ?? style("no link", .faint),
    ]
}

/// `plain` resets first: gum styles its first row as selected (bold pink),
/// which would otherwise show through on an unstyled cell.
private enum SGR: String {
    case plain = "0", bold = "1", faint = "2", italic = "3", strikethrough = "9"
    case green = "32", yellow = "33", blue = "34", cyan = "36"
}

private func style(_ text: String, _ codes: SGR...) -> String {
    "\u{1B}[\(codes.map(\.rawValue).joined(separator: ";"))m\(text)\u{1B}[0m"
}
