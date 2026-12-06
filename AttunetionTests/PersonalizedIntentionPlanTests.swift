import Testing
@testable import Attunetion

@MainActor
struct PersonalizedIntentionPlanTests {
    @Test func selectsTheRequestedDayFromAnUnorderedResponse() throws {
        let response = WeeklyIntentionsResponse(intentions: [
            idea("Listen without rushing", "day", "2026-12-08"),
            idea(" Make room to listen. ", "day", "2026-12-05"),
            idea("Slow down before dinner", "week", "2026-12-05"),
            idea("Pause before replying", "day", "2026-12-06"),
            idea("Build space for connection", "month", "2026-12-01"),
            idea("Duplicate date", "day", "2026-12-06"),
            idea("Outside this plan", "day", "2026-12-12")
        ], weekStartDate: "2026-12-05", weekEndDate: "2026-12-11")

        let plan = try PersonalizedIntentionPlan(response: response)
        #expect(plan.daily.text == "Make room to listen.")
        #expect(plan.weekly.scope == .week)
        #expect(plan.monthly.scope == .month)
        #expect(plan.otherDailyIdeas.map(\.date) == ["2026-12-06", "2026-12-08"])
    }

    @Test func rejectsAMissingOrBlankSuggestionForTheRequestedDay() {
        let response = WeeklyIntentionsResponse(intentions: [
            idea(" ", "day", "2026-12-05"),
            idea("Listen without rushing", "day", "2026-12-06"),
            idea("Slow down before dinner", "week", "2026-12-05"),
            idea("Build space for connection", "month", "2026-12-01")
        ], weekStartDate: "2026-12-05", weekEndDate: "2026-12-11")

        #expect(throws: APIClient.APIError.self) {
            try PersonalizedIntentionPlan(response: response)
        }
    }

    private func idea(_ text: String, _ scope: String, _ date: String) -> WeeklyIntention {
        WeeklyIntention(date: date, text: text, scope: scope)
    }
}
