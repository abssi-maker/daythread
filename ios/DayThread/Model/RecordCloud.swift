import DayThreadCore
import FirebaseAuth
import FirebaseFirestore
import Foundation

struct RouteLog: Codable, Hashable {
  let task: String // draft | question | photo
  let device: String
  let model: String // response.rawResponse.modelVersion
}

struct SourceRequest: Identifiable, Hashable {
  let id: String
  let line: String
  let ask: String
  let status: String
  let answeredInRevision: Int?
}

/// Firestore holds approved revisions only. Revisions are append-only (see firestore.rules).
@MainActor
final class RecordCloud {
  private let db = Firestore.firestore()
  private var listener: ListenerRegistration?

  private func record(_ id: String) -> DocumentReference { db.collection("records").document(id) }

  private func signIn() async throws {
    if Auth.auth().currentUser == nil { _ = try await Auth.auth().signInAnonymously() }
  }

  func latestRevision(recordId: String) async throws -> Int {
    try await signIn()
    let snap = try await record(recordId).getDocument()
    return snap.data()?["latestRevision"] as? Int ?? 0
  }

  func publish(recordId: String, number: Int, revision: [String: Any], answering: [SourceRequest]) async throws {
    try await signIn()
    var data = revision
    data["publishedAt"] = FieldValue.serverTimestamp()
    try await record(recordId).collection("revisions").document(String(number)).setData(data)
    try await record(recordId).setData([
      "title": Config.recordTitle, "demo": true, "latestRevision": number,
      "updatedAt": FieldValue.serverTimestamp(),
    ], merge: true)
    for req in answering {
      try await record(recordId).collection("requests").document(req.id)
        .updateData(["status": "answered", "answeredInRevision": number])
    }
  }

  func watchRequests(recordId: String, onChange: @escaping ([SourceRequest]) -> Void) {
    listener?.remove()
    listener = record(recordId).collection("requests").addSnapshotListener { snap, _ in
      let reqs = (snap?.documents ?? []).map { d -> SourceRequest in
        let x = d.data()
        return SourceRequest(id: d.documentID, line: x["line"] as? String ?? "", ask: x["ask"] as? String ?? "",
                             status: x["status"] as? String ?? "open", answeredInRevision: x["answeredInRevision"] as? Int)
      }
      Task { @MainActor in onChange(reqs) }
    }
  }
}

/// Codable → Firestore dictionary.
func firestoreValue<T: Encodable>(_ value: T) -> Any {
  guard let data = try? JSONEncoder().encode(value),
        let obj = try? JSONSerialization.jsonObject(with: data) else { return NSNull() }
  return obj
}
