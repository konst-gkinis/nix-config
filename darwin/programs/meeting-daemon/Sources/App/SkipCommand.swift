import Foundation

/// The meetings `meeting-daemon skip` told the daemon to leave alone, in
/// `$XDG_STATE_HOME/meeting-daemon/skipped-meetings` (default ~/.local/state).
/// Read on every tick, so skipping needs no daemon restart.
enum SkipList {
    static var url: URL {
        let state = ProcessInfo.processInfo.environment["XDG_STATE_HOME"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/state")
        return state.appendingPathComponent("meeting-daemon/skipped-meetings")
    }

    static func load() -> [SkippedMeeting] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return parseSkipList(text)
    }

    static func save(_ skipped: [SkippedMeeting]) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try formatSkipList(pruneSkipList(skipped, now: Date())).write(to: url, atomically: true, encoding: .utf8)
    }
}

/// The internal commands behind `md skip` / `md unskip`, which pick with gum:
///
/// - `skip-candidates`: the rest of today's meetings not skipped yet
/// - `skipped`: the skipped meetings not over yet
///
/// print one `<label>\t<value>` line each (gum's `--label-delimiter`), and
/// `skip` / `unskip` read the picked values (`<start, Unix seconds> <title>`)
/// from stdin.
func skipCommand(_ args: [String]) -> Never {
    logToStderr = true
    let now = Date()
    // A meeting that started a moment ago is still joined late (Leads.lateGrace).
    let from = now - Leads().lateGrace
    let skipped = SkipList.load()
    switch args.first {
    case "skip-candidates":
        let endOfDay = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now))!
        let meetings = collectMeetings(makeSources(), from: from, to: endOfDay)
        printRows(skipCandidates(meetings, skipped: skipped).map(SkippedMeeting.init))

    case "skipped":
        printRows(skipped.filter { $0.start > from }.sorted { $0.start < $1.start })

    case "skip":
        let picked = readPicked().filter { new in !skipped.contains { $0.key == new.key } }
        save(skipped + picked)
        for meeting in picked { print("Skipping \(label(meeting)): no alarms, Meet tab or joining.") }

    case "unskip":
        let keys = Set(readPicked().map(\.key))
        save(skipped.filter { !keys.contains($0.key) })
        for meeting in skipped where keys.contains(meeting.key) { print("No longer skipping \(label(meeting)).") }

    default:
        fail("unknown skip command")
    }
    exit(0)
}

private func label(_ meeting: SkippedMeeting) -> String {
    "\(timeOfDay.string(from: meeting.start))  \(meeting.title)"
}

private func printRows(_ meetings: [SkippedMeeting]) {
    for meeting in meetings {
        let title = meeting.title.replacingOccurrences(of: "\n", with: " ")
        print("\(label(meeting))\t\(Int(meeting.start.timeIntervalSince1970)) \(title)")
    }
}

private func readPicked() -> [SkippedMeeting] {
    var picked: [SkippedMeeting] = []
    while let line = readLine() {
        let fields = line.split(separator: " ", maxSplits: 1)
        guard fields.count == 2, let seconds = Int(fields[0]) else { fail("not a picked meeting: \(line)") }
        picked.append(SkippedMeeting(title: String(fields[1]), start: Date(timeIntervalSince1970: TimeInterval(seconds))))
    }
    return picked
}

private func save(_ skipped: [SkippedMeeting]) {
    do { try SkipList.save(skipped) } catch { fail("couldn't write \(SkipList.url.path): \(error)") }
}
