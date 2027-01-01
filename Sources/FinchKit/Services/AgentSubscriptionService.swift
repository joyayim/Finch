import CryptoKit
import Foundation
import Observation

public enum AgentSubscriptionStatus: Equatable, Sendable {
    case unavailable
    case inactive
    case active
    case expired
}

public enum AgentSubscriptionError: LocalizedError, Sendable {
    case issuerUnavailable
    case invalidReceipt
    case expiredReceipt
    case receiptStorageUnavailable

    public var errorDescription: String? {
        switch self {
        case .issuerUnavailable: "Finch subscription activation is unavailable in this build."
        case .invalidReceipt: "Finch could not verify this receipt for this installation."
        case .expiredReceipt: "This subscription receipt has expired."
        case .receiptStorageUnavailable: "Finch could not update the subscription receipt on this Mac."
        }
    }
}

/// Verifies short-lived access receipts issued by the Finch billing service.
/// The bundled key is public; the billing service owns the signing key.
@MainActor
@Observable
public final class AgentSubscriptionService {
    public static let maximumReceiptSize = 8_192
    static let maximumLeaseDuration: TimeInterval = 7 * 24 * 60 * 60

    public let installationID: String
    private let publicKey: Curve25519.Signing.PublicKey?
    private let receiptStore: (any AgentSubscriptionReceiptStore)?
    private let now: @Sendable () -> Date
    private var lease: Lease?
    private var clockRevision = 0
    @ObservationIgnored private var expirationTask: Task<Void, Never>?

    public convenience init(defaults: UserDefaults = .standard) {
        let defaultsKey = "finch.installationID"
        let installationID = (defaults.string(forKey: defaultsKey).flatMap(UUID.init(uuidString:)) ?? UUID())
            .uuidString.lowercased()
        defaults.set(installationID, forKey: defaultsKey)
        let publicKey = (Bundle.main.object(forInfoDictionaryKey: "FinchAgentSubscriptionPublicKey") as? String)
            .flatMap { Data(base64Encoded: $0) }
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        let store = directory.map {
            FileAgentSubscriptionReceiptStore(url: $0
                .appendingPathComponent("Finch", isDirectory: true)
                .appendingPathComponent("agent_subscription.json"))
        }
        self.init(entitlementPublicKey: publicKey, installationID: installationID, receiptStore: store)
    }

    init(
        entitlementPublicKey: Data?,
        installationID: String,
        receiptStore: (any AgentSubscriptionReceiptStore)? = nil,
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.installationID = installationID
        self.publicKey = entitlementPublicKey.flatMap { try? Curve25519.Signing.PublicKey(rawRepresentation: $0) }
        self.receiptStore = receiptStore
        self.now = now
        if publicKey != nil, let data = try? receiptStore?.load() {
            self.lease = try? verifiedLease(from: data)
        }
        scheduleExpiration()
    }

    public var status: AgentSubscriptionStatus {
        _ = clockRevision
        guard publicKey != nil else { return .unavailable }
        guard let lease, lease.issuedAt <= now().addingTimeInterval(60) else { return .inactive }
        return lease.expiresAt > now() ? .active : .expired
    }

    public var hasAgentObservability: Bool { status == .active }

    public var isDevelopmentAccess: Bool { hasAgentObservability && lease?.accessType == .development }

    public var accessExpiresAt: Date? { lease?.expiresAt }

    public func importReceipt(_ data: Data) throws {
        let next = try verifiedLease(from: data)
        guard next.expiresAt > now() else { throw AgentSubscriptionError.expiredReceipt }
        do { try receiptStore?.save(data) }
        catch { throw AgentSubscriptionError.receiptStorageUnavailable }
        lease = next
        scheduleExpiration()
    }

    public func removeReceipt() throws {
        do { try receiptStore?.remove() }
        catch { throw AgentSubscriptionError.receiptStorageUnavailable }
        lease = nil
        scheduleExpiration()
    }

    private func scheduleExpiration() {
        expirationTask?.cancel()
        expirationTask = nil
        guard let expiration = lease?.expiresAt, expiration > now() else { return }
        expirationTask = Task { [weak self] in
            while let remaining = self?.lease?.expiresAt.timeIntervalSince(self?.now() ?? .distantFuture),
                  remaining > 0 {
                do { try await Task.sleep(for: .seconds(min(60, remaining))) }
                catch { return }
                guard !Task.isCancelled else { return }
                self?.clockRevision &+= 1
            }
        }
    }

    private func verifiedLease(from data: Data) throws -> Lease {
        guard let publicKey else { throw AgentSubscriptionError.issuerUnavailable }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard data.count <= Self.maximumReceiptSize,
              let envelope = try? decoder.decode(Envelope.self, from: data),
              let payload = Data(base64Encoded: envelope.payload),
              let signature = Data(base64Encoded: envelope.signature),
              publicKey.isValidSignature(signature, for: payload),
              let lease = try? decoder.decode(Lease.self, from: payload),
              lease.version == 1, lease.issuer == "finch-billing",
              lease.audience == "com.finch.dynamicisland", lease.feature == "agent_observability",
              lease.installationID == installationID,
              lease.issuedAt <= now().addingTimeInterval(60),
              lease.expiresAt > lease.issuedAt,
              lease.expiresAt.timeIntervalSince(lease.issuedAt) <= Self.maximumLeaseDuration else {
            throw AgentSubscriptionError.invalidReceipt
        }
        return lease
    }

    private struct Envelope: Decodable {
        let payload: String
        let signature: String
    }

    private enum AccessType: String, Decodable {
        case subscription
        case development
    }

    private struct Lease: Decodable {
        let version: Int
        let issuer: String
        let audience: String
        let feature: String
        let accessType: AccessType?
        let installationID: String
        let issuedAt: Date
        let expiresAt: Date
    }
}

@MainActor
protocol AgentSubscriptionReceiptStore {
    func load() throws -> Data
    func save(_ receipt: Data) throws
    func remove() throws
}

private struct FileAgentSubscriptionReceiptStore: AgentSubscriptionReceiptStore {
    let url: URL

    func load() throws -> Data {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        return try file.read(upToCount: AgentSubscriptionService.maximumReceiptSize + 1) ?? Data()
    }

    func save(_ receipt: Data) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try receipt.write(to: url, options: .atomic)
    }

    func remove() throws {
        do { try FileManager.default.removeItem(at: url) }
        catch let error as CocoaError where error.code == .fileNoSuchFile {}
    }
}
