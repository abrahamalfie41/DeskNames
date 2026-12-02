import Foundation
import ServiceManagement
import Testing
@testable import DeskNames

// Uses a fake service, so no real login item is ever added or removed.
final class FakeLoginService: LoginItemService {
    var status: SMAppService.Status = .notRegistered
    var registeredStatus: SMAppService.Status = .enabled
    var registrationFails = false
    var unregistrationFails = false
    var registrations = 0
    var unregistrations = 0
    var approvalRequests = 0
    func register() throws {
        registrations += 1
        if registrationFails { throw failure }
        status = registeredStatus
    }
    func unregister() throws {
        unregistrations += 1
        if unregistrationFails { throw failure }
        status = .notRegistered
    }
    func openApprovalSettings() { approvalRequests += 1 }
    private var failure: Error { NSError(domain: "DeskNamesTests", code: 1, userInfo: [NSLocalizedDescriptionKey: "Denied."]) }
}

@Suite struct LoginItemTests {
    let service = FakeLoginService()

    @Test func readingStatusDoesNotRegister() {
        let model = LoginItemSettingsState(service: service)
        #expect(!model.enabled && service.registrations == 0)
    }
    @Test func enableAndDisable() {
        let model = LoginItemSettingsState(service: service)
        model.setEnabled(true)
        #expect(model.enabled && !model.needsApproval && service.registrations == 1)
        model.setEnabled(true)
        #expect(service.registrations == 1, "Doesn't register twice")
        #expect(LoginItemSettingsState(service: service).enabled, "Reads macOS's real state")
        model.setEnabled(false)
        #expect(!model.enabled && service.unregistrations == 1)
    }
    @Test func failuresShowTheRealState() {
        let model = LoginItemSettingsState(service: service)
        service.registrationFails = true
        model.setEnabled(true)
        #expect(!model.enabled && model.errorMessage != nil && !model.updating)
        service.registrationFails = false
        model.setEnabled(true)
        service.unregistrationFails = true
        model.setEnabled(false)
        #expect(model.enabled && model.errorMessage != nil && !model.updating)
    }
    @Test func pendingApproval() {
        let model = LoginItemSettingsState(service: service)
        service.registeredStatus = .requiresApproval
        model.setEnabled(true)
        #expect(model.enabled && model.needsApproval && model.errorMessage == nil)
        model.reviewApproval()
        #expect(service.approvalRequests == 1)
        model.setEnabled(false)
        #expect(!model.enabled && !model.needsApproval)
    }
    @Test func reflectsChangesMadeOutsideTheApp() {
        let model = LoginItemSettingsState(service: service)
        service.status = .enabled
        model.refresh()
        #expect(model.enabled && !model.needsApproval)
        service.status = .notRegistered
        model.refresh()
        #expect(!model.enabled)
        service.status = .notFound
        model.refresh()
        #expect(!model.enabled && !model.needsApproval)
    }
}
