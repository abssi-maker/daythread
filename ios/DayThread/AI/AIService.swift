import DayThreadCore
import FirebaseAILogic
import UIKit

/// One AI result and the model that actually produced it, read from the response.
struct AIResult {
  let id = UUID()
  let text: String
  let modelVersion: String // response.rawResponse.modelVersion
  var onDevice: Bool { isOnDevice(modelVersion: modelVersion) }
}

/// Every AI call in the app goes through Firebase AI Logic.
@MainActor
final class AIService {
  private let ai = FirebaseAI.firebaseAI(backend: .googleAI())
  private lazy var cloudModel = ai.geminiModel(name: Config.cloudModel)
  private let systemModel = FirebaseAI.SystemLanguageModel.default

  /// Apple's system model first, Gemini second. A new session per call keeps each request single-turn
  /// and short (local requests must stay under 4,096 tokens and run in the foreground).
  private func hybridSession(instructions: String?) -> GenerativeModelSession {
    ai.generativeModelSession(
      model: HybridModel(primary: systemModel, secondary: cloudModel),
      instructions: instructions
    )
  }

  /// Drafting from typed notes: text only, so it runs on device when Apple's model is ready, offline included.
  func draft(notes: [Source]) async throws -> AIResult {
    try await respond(draftPrompt(notes: notes), instructions: draftInstructions)
  }

  func reask(notes: [Source], validIds: [String]) async throws -> AIResult {
    try await respond(draftPrompt(notes: notes) + "\n\nOnly these IDs exist: \(validIds.joined(separator: ", ")).",
                      instructions: draftInstructions)
  }

  func ask(_ prompt: String) async throws -> AIResult {
    try await respond(prompt, instructions: nil)
  }

  /// The board photo. Firebase's on-device path on iPhone takes text only, so the hybrid session hands
  /// images to Gemini. If the hybrid path rejects the image, the photo goes straight to a cloud model.
  func readPhoto(_ image: UIImage) async throws -> AIResult {
    do {
      let response = try await hybridSession(instructions: nil).respond(to: image, photoPrompt)
      return AIResult(text: response.content, modelVersion: response.rawResponse.modelVersion)
    } catch {
      let model = ai.generativeModel(modelName: Config.cloudModel)
      let response = try await model.generateContent(image, photoPrompt)
      return AIResult(text: response.text ?? "", modelVersion: response.modelVersion)
    }
  }

  private func respond(_ prompt: String, instructions: String?) async throws -> AIResult {
    let response = try await hybridSession(instructions: instructions).respond(to: prompt)
    return AIResult(text: response.content, modelVersion: response.rawResponse.modelVersion)
  }

  /// What the SDK says about Apple's model; shown on screen when drafting will go to the cloud.
  static func availability() -> (ready: Bool, reason: String) {
    switch FirebaseAI.SystemLanguageModel.default.availability {
    case .available:
      return (true, "Apple on-device model ready")
    case .unavailable(.deviceNotEligible):
      return (false, "This device doesn't support Apple Intelligence (deviceNotEligible)")
    case .unavailable(.appleIntelligenceNotEnabled):
      return (false, "Apple Intelligence is off (appleIntelligenceNotEnabled)")
    case .unavailable(.modelNotReady):
      return (false, "Apple's model is still downloading (modelNotReady)")
    case let .unavailable(reason):
      return (false, "Apple's model is unavailable (\(reason))")
    }
  }
}
