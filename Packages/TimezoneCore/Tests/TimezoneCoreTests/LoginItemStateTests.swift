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
        let failedOn = LoginItemState(status: .notRegistered, afterChangeTo: true)
        #expect(!failedOn.isOn)
        #expect(failedOn.message == .changeFailed)

        let failedOnNotFound = LoginItemState(status: .notFound, afterChangeTo: true)
        #expect(!failedOnNotFound.isOn)
        #expect(failedOnNotFound.message == .changeFailed)

        let failedOff = LoginItemState(status: .enabled, afterChangeTo: false)
        #expect(failedOff.isOn)
        #expect(failedOff.message == .changeFailed)
    }

    @Test("A failed call that ends at the requested value shows no error")
    func failedButAlreadyThere() {
        // register() fails when the app is already a login item.
        let alreadyOn = LoginItemState(status: .enabled, afterChangeTo: true)
        #expect(alreadyOn.isOn)
        #expect(alreadyOn.message == nil)

        // unregister() fails when the app is not a login item.
        let alreadyOff = LoginItemState(status: .notRegistered, afterChangeTo: false)
        #expect(!alreadyOff.isOn)
        #expect(alreadyOff.message == nil)
    }

    @Test("The approval text comes before the error text")
    func approvalFirst() {
        let failedOn = LoginItemState(status: .requiresApproval, afterChangeTo: true)
        #expect(failedOn.isOn)
        #expect(failedOn.message == .needsApproval)

        let failedOff = LoginItemState(status: .requiresApproval, afterChangeTo: false)
        #expect(failedOff.isOn)
        #expect(failedOff.message == .needsApproval)
    }

    @Test("A call without an error that leaves the status shows the error text")
    func callWithoutEffect() {
        // register() returned, but the status is still "not registered".
        let noEffectOn = LoginItemState(status: .notRegistered, afterChangeTo: true)
        #expect(!noEffectOn.isOn)
        #expect(noEffectOn.message == .changeFailed)

        // unregister() returned, but the app is still a login item.
        let noEffectOff = LoginItemState(status: .enabled, afterChangeTo: false)
        #expect(noEffectOff.isOn)
        #expect(noEffectOff.message == .changeFailed)
    }

    @Test("A change that reaches the requested value shows no text")
    func successfulChange() {
        let on = LoginItemState(status: .enabled, afterChangeTo: true)
        #expect(on == LoginItemState(status: .enabled))
        let off = LoginItemState(status: .notRegistered, afterChangeTo: false)
        #expect(off == LoginItemState(status: .notRegistered))
    }
}
