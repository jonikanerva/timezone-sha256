import Testing
import TimezoneCore

@Suite("Open at login switch")
struct LoginItemStateTests {
    @Test("Each status maps to a switch value and a text")
    func statuses() {
        let enabled = LoginItemState(status: .enabled)
        #expect(enabled.isOn)
        #expect(enabled.message == nil)

        let notRegistered = LoginItemState(status: .notRegistered)
        #expect(!notRegistered.isOn)
        #expect(notRegistered.message == nil)

        let notFound = LoginItemState(status: .notFound)
        #expect(!notFound.isOn)
        #expect(notFound.message == nil)

        let approval = LoginItemState(status: .requiresApproval)
        #expect(approval.isOn)
        #expect(approval.message == .needsApproval)
    }

    @Test("A failed change shows the real status and the error text")
    func failedChange() {
        let failedOn = LoginItemState(status: .notRegistered, failedChangeTo: true)
        #expect(!failedOn.isOn)
        #expect(failedOn.message == .changeFailed)

        let failedOnNotFound = LoginItemState(status: .notFound, failedChangeTo: true)
        #expect(!failedOnNotFound.isOn)
        #expect(failedOnNotFound.message == .changeFailed)

        let failedOff = LoginItemState(status: .enabled, failedChangeTo: false)
        #expect(failedOff.isOn)
        #expect(failedOff.message == .changeFailed)
    }

    @Test("A failed call that ends at the requested value shows no error")
    func failedButAlreadyThere() {
        // register() fails when the app is already a login item.
        let alreadyOn = LoginItemState(status: .enabled, failedChangeTo: true)
        #expect(alreadyOn.isOn)
        #expect(alreadyOn.message == nil)

        // unregister() fails when the app is not a login item.
        let alreadyOff = LoginItemState(status: .notRegistered, failedChangeTo: false)
        #expect(!alreadyOff.isOn)
        #expect(alreadyOff.message == nil)
    }

    @Test("The approval text comes before the error text")
    func approvalFirst() {
        let failedOn = LoginItemState(status: .requiresApproval, failedChangeTo: true)
        #expect(failedOn.isOn)
        #expect(failedOn.message == .needsApproval)

        let failedOff = LoginItemState(status: .requiresApproval, failedChangeTo: false)
        #expect(failedOff.isOn)
        #expect(failedOff.message == .needsApproval)
    }
}
