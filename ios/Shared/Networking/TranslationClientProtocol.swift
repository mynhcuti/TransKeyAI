import Foundation

public protocol TranslationClientProtocol: Sendable {
    func translate(_ request: TranslationRequest) async throws -> TranslationResponse
}
