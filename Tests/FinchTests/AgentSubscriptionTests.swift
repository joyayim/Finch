import CryptoKit
import Foundation
import Testing
@testable import FinchKit

@MainActor
@Suite("Agent Observability Subscription")
struct AgentSubscriptionTests {
    @Test func noBundledIssuerCannotEnableAccess() {
        let subscription = AgentSubscriptionService(entitlementPublicKey: nil, installationID: "test")
        #expect(subscription.status == .unavailable)
        #expect(!subscription.hasAgentObservability)
        #expect(!subscription.isDevelopmentAccess)
    }

    @Test func verifiedReceiptPersistsAndRemovalLocksAccess() throws {
        let fixture = AgentSubscriptionFixture()
        let store = MemoryReceiptStore()
        let subscription = fixture.subscription(store: store)
        #expect(subscription.status == .inactive)

        try subscription.importReceipt(fixture.receipt())
        #expect(subscription.status == .active)
        #expect(fixture.subscription(store: store).status == .active)
        try subscription.removeReceipt()
        #expect(subscription.status == .inactive)
        #expect(fixture.subscription(store: store).status == .inactive)
    }

    @Test func rejectsIncorrectInstallationWrongIssuerAndInvalidLease() throws {
        let fixture = AgentSubscriptionFixture()
        let store = MemoryReceiptStore()
        let subscription = fixture.subscription(store: store)
        let wrongInstallation = try fixture.receipt(installationID: "another-installation")
        let wrongKey = try AgentSubscriptionFixture().receipt()
        let extendedLease = try fixture.receipt(duration: AgentSubscriptionService.maximumLeaseDuration + 1)
        let wrongFeature = try fixture.receipt(feature: "other_feature")
        let futureIssue = try fixture.receipt(issueOffset: 10 * 60)

        for receipt in [wrongInstallation, wrongKey, extendedLease, wrongFeature, futureIssue] {
            #expect(throws: AgentSubscriptionError.invalidReceipt) {
                try subscription.importReceipt(receipt)
            }
            #expect(subscription.status == .inactive)
            #expect(store.data == nil)
        }
    }

    @Test func expiryIsCheckedEvenWithoutReloadingOrAwaitingTimer() throws {
        let fixture = AgentSubscriptionFixture()
        let store = MemoryReceiptStore()
        let subscription = fixture.subscription(store: store)
        let receipt = try fixture.receipt(duration: 120)
        try subscription.importReceipt(receipt)
        #expect(subscription.hasAgentObservability)

        fixture.clock.advance(by: 120)
        #expect(subscription.status == .expired)
        #expect(!subscription.hasAgentObservability)
        #expect(fixture.subscription(store: store).status == .expired)
        #expect(throws: AgentSubscriptionError.expiredReceipt) {
            try subscription.importReceipt(receipt)
        }
    }

    @Test func signedDevelopmentAccessIsExplicitAndExpires() throws {
        let fixture = AgentSubscriptionFixture()
        let store = MemoryReceiptStore()
        let subscription = fixture.subscription(store: store)

        try subscription.importReceipt(fixture.receipt())
        #expect(subscription.hasAgentObservability)
        #expect(!subscription.isDevelopmentAccess)

        try subscription.importReceipt(fixture.receipt(accessType: "subscription"))
        #expect(subscription.hasAgentObservability)
        #expect(!subscription.isDevelopmentAccess)

        let developmentReceipt = try fixture.receipt(duration: 120, accessType: "development")
        try subscription.importReceipt(developmentReceipt)
        #expect(subscription.isDevelopmentAccess)
        #expect(fixture.subscription(store: store).isDevelopmentAccess)

        let unknownType = try fixture.receipt(accessType: "unknown")
        #expect(throws: AgentSubscriptionError.invalidReceipt) {
            try subscription.importReceipt(unknownType)
        }
        #expect(subscription.isDevelopmentAccess)
        #expect(store.data == developmentReceipt)

        fixture.clock.advance(by: 120)
        #expect(subscription.status == .expired)
        #expect(!subscription.isDevelopmentAccess)
        #expect(!fixture.subscription(store: store).isDevelopmentAccess)
    }
}

@MainActor
struct AgentSubscriptionFixture {
    let clock = TestSubscriptionClock()
    private let key = Curve25519.Signing.PrivateKey()
    private let installationID = "0674c806-65cf-4f9e-bf8e-9726895782f9"
    private let startsAt = Date(timeIntervalSince1970: 1_800_000_000)

    static func active() throws -> AgentSubscriptionService {
        let fixture = Self()
        let subscription = fixture.subscription()
        try subscription.importReceipt(fixture.receipt())
        return subscription
    }

    func subscription(store: (any AgentSubscriptionReceiptStore)? = nil) -> AgentSubscriptionService {
        AgentSubscriptionService(
            entitlementPublicKey: key.publicKey.rawRepresentation,
            installationID: installationID,
            receiptStore: store,
            now: clock.now
        )
    }

    func receipt(
        duration: TimeInterval = 3_600,
        issueOffset: TimeInterval = 0,
        installationID: String? = nil,
        feature: String = "agent_observability",
        accessType: String? = nil
    ) throws -> Data {
        let issueTime = startsAt.timeIntervalSince1970 + issueOffset
        var claims: [String: Any] = [
            "version": 1,
            "issuer": "finch-billing",
            "audience": "com.finch.dynamicisland",
            "feature": feature,
            "installationID": installationID ?? self.installationID,
            "issuedAt": issueTime,
            "expiresAt": issueTime + duration
        ]
        if let accessType { claims["accessType"] = accessType }
        let payload = try JSONSerialization.data(withJSONObject: claims)
        return try JSONSerialization.data(withJSONObject: [
            "payload": payload.base64EncodedString(),
            "signature": key.signature(for: payload).base64EncodedString()
        ])
    }
}

final class TestSubscriptionClock: @unchecked Sendable {
    private let lock = NSLock()
    private var date = Date(timeIntervalSince1970: 1_800_000_000)

    func now() -> Date { lock.withLock { date } }

    func advance(by seconds: TimeInterval) {
        lock.withLock { date = date.addingTimeInterval(seconds) }
    }
}

@MainActor
private final class MemoryReceiptStore: AgentSubscriptionReceiptStore {
    var data: Data?

    func load() throws -> Data {
        guard let data else { throw CocoaError(.fileNoSuchFile) }
        return data
    }

    func save(_ receipt: Data) throws { data = receipt }
    func remove() throws { data = nil }
}
