import Testing

@testable import Tinycast

@Suite("Dialog request")
struct DialogRequestTests {
    private static func request(_ roles: [DialogAction.Role], defaultIndex: Int) -> DialogRequest {
        DialogRequest(
            title: "", symbol: nil, actions: roles.map { DialogAction(title: "", role: $0) },
            defaultIndex: defaultIndex, cancelIndex: roles.lastIndex(of: .cancel) ?? 0)
    }

    @Test func theDefaultActionIsThePrimaryOne() {
        #expect(Self.request([.standard, .standard, .cancel], defaultIndex: 1).primaryIndex == 1)
        #expect(Self.request([.cancel, .standard], defaultIndex: 1).primaryIndex == 1)
    }

    /// "Always Allow" comes before "Run Once", and must not be the one that stands out.
    @Test func aDefaultOnCancelNeverPromotesTheBroadestChoice() {
        #expect(Self.request([.standard, .standard, .cancel], defaultIndex: 2).primaryIndex == 1)
        #expect(Self.request([.destructive, .cancel], defaultIndex: 1).primaryIndex == 0)
    }

    @Test func aLoneDismissalIsPrimary() {
        #expect(Self.request([.cancel], defaultIndex: 0).primaryIndex == 0)
    }
}
