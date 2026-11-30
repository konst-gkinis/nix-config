import Foundation

func runSkipTests() {
    test("drops the actions for a skipped meeting") {
        let skipped = buildMeeting(title: "SKIPPED_TITLE", start: meetingStart)
        let alarm = Action.alarm(skipped, minutesLeft: 10)

        let split = partitionSkipped([alarm], skipped: [SkippedMeeting(skipped)])

        expectEqual(split.perform, [])
        expectEqual(split.skip, [alarm])
    }

    test("keeps the actions for a meeting that isn't skipped") {
        let kept = buildMeeting(title: "KEPT_TITLE", start: meetingStart)
        let join = Action.ensureJoined(kept)
        let other = SkippedMeeting(buildMeeting(title: "SKIPPED_TITLE", start: meetingStart))

        let split = partitionSkipped([join], skipped: [other])

        expectEqual(split.perform, [join])
    }

    test("skipping one occurrence leaves the next one of the series alone") {
        let today = buildMeeting(start: meetingStart, eventID: "SERIES_ID")
        let tomorrow = buildMeeting(start: meetingStart + 86400, eventID: "SERIES_ID")
        let tab = Action.openTab(tomorrow)

        let split = partitionSkipped([tab], skipped: [SkippedMeeting(today)])

        expectEqual(split.perform, [tab])
    }

    test("a skipped meeting still matches when its title changes case") {
        let meeting = buildMeeting(title: "Weekly Sync", start: meetingStart)
        let skipped = SkippedMeeting(title: "weekly sync", start: meetingStart)

        let split = partitionSkipped([.openTab(meeting)], skipped: [skipped])

        expectEqual(split.perform, [])
    }

    test("does not offer an already skipped meeting to skip") {
        let skipped = buildMeeting(title: "SKIPPED_TITLE")
        let offered = buildMeeting(title: "OFFERED_TITLE")

        let candidates = skipCandidates([skipped, offered], skipped: [SkippedMeeting(skipped)])

        expectEqual(candidates, [offered])
    }

    test("prunes skipped meetings that started over a day ago") {
        let old = SkippedMeeting(title: "OLD_TITLE", start: meetingStart - 86401)
        let recent = SkippedMeeting(title: "RECENT_TITLE", start: meetingStart - 3600)

        let pruned = pruneSkipList([old, recent], now: meetingStart)

        expectEqual(pruned, [recent])
    }

    test("skip list reads back what it wrote") {
        let list = [
            SkippedMeeting(title: "FIRST_TITLE", start: meetingStart),
            SkippedMeeting(title: "SECOND\tTITLE", start: meetingStart + 3600),
        ]

        let parsed = parseSkipList(formatSkipList(list))

        expectEqual(parsed, list)
    }

    test("skip list ignores malformed lines") {
        let text = "NOT_A_TIME\tMEETING_TITLE\n\n1800000000\tMEETING_TITLE\n"

        let parsed = parseSkipList(text)

        expectEqual(parsed, [SkippedMeeting(title: "MEETING_TITLE", start: meetingStart)])
    }
}
