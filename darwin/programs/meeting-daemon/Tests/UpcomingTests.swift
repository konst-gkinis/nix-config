import Foundation

func runUpcomingTests() {
    test("marks a skipped meeting as skipped") {
        let meeting = buildMeeting(title: "SKIPPED_TITLE")

        let rows = upcomingRows([meeting], skipped: [SkippedMeeting(meeting)], now: meetingStart - 3600)

        expectEqual(rows.map(\.skipped), [true])
    }

    test("leaves a meeting that isn't skipped unmarked") {
        let meeting = buildMeeting(title: "KEPT_TITLE")
        let other = SkippedMeeting(buildMeeting(title: "SKIPPED_TITLE"))

        let rows = upcomingRows([meeting], skipped: [other], now: meetingStart - 3600)

        expectEqual(rows.map(\.skipped), [false])
    }

    test("marks a meeting starting within 15 minutes as soon") {
        let meeting = buildMeeting(start: meetingStart)

        let rows = upcomingRows([meeting], skipped: [], now: meetingStart - 15 * 60)

        expectEqual(rows.map(\.soon), [true])
    }

    test("a meeting more than 15 minutes away is not soon") {
        let meeting = buildMeeting(start: meetingStart)

        let rows = upcomingRows([meeting], skipped: [], now: meetingStart - 16 * 60)

        expectEqual(rows.map(\.soon), [false])
    }
}
