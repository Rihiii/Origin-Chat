import Foundation
import Security

/// Saves Origin-Chat messages to Supabase so Muse can fetch them every
/// 30 minutes, review them in the AI5 meeting, and turn screened excerpts
/// into training data.
///
/// Setup (Settings screen):
///   - Supabase project URL, e.g. https://<project-ref>.supabase.co
///   - Supabase anon key (insert-only via RLS; safe to keep on device)
/// The service_role key must NEVER be entered in the app.
///
/// Behaviour:
///   - Every user/assistant message is queued locally first, then uploaded.
///   - Uploads are retried on next launch / next message if offline.
///   - client_message_id makes retries idempotent (unique constraint).
enum HistorySync {
    private static let queueKey = "origin.historySync.queue.v1"
    private static let urlKey = "origin.historySync.supabaseURL"
    private static let keychainAccount = "origin.historySync.anonKey"

    struct QueuedMessage: Codable {
        let conversationID: UUID
        let clientMessageID: UUID
        let role: String
        let content: String
        let modelCycle: Int?
        let modelName: String?
        let clientCreatedAt: Date
    }

    private struct Payload: Encodable {
        let conversation_id: String
        let client_message_id: String
        let role: String
        let content: String
        let model_cycle: Int?
        let model_name: String?
        let client_created_at: String
    }

    // MARK: - Settings

    static var supabaseURL: String {
        get { UserDefaults.standard.string(forKey: urlKey) ?? "https://wxwcirlohijvzsxyrwpt.supabase.co" }
        set { UserDefaults.standard.set(newValue, forKey: urlKey) }
    }

    static var anonKey: String {
        get { readKeychain() ?? "" }
        set { saveKeychain(newValue) }
    }

    static var isConfigured: Bool {
        !supabaseURL.trimmingCharacters(in: .whitespaces).isEmpty && !anonKey.isEmpty
    }

    // MARK: - Queue + upload

    /// Call after appending a message in ChatView.send().
    static func record(conversationID: UUID, role: String, content: String,
                       modelCycle: Int?, modelName: String?) {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var queue = loadQueue()
        queue.append(QueuedMessage(
            conversationID: conversationID,
            clientMessageID: UUID(),
            role: role,
            content: String(trimmed.prefix(8000)),
            modelCycle: modelCycle,
            modelName: modelName,
            clientCreatedAt: Date()))
        saveQueue(queue)
        Task { await flush() }
    }

    /// Uploads queued messages. Safe to call repeatedly; duplicates are
    /// rejected by the unique client_message_id and treated as delivered.
    static func flush() async {
        guard isConfigured,
              let base = URL(string: supabaseURL.trimmingCharacters(in: .whitespaces)
                  .trimmingCharacters(in: CharacterSet(charactersIn: "/"))),
              let endpoint = URL(string: base.absoluteString + "/rest/v1/origin_chat_messages")
        else { return }

        var queue = loadQueue()
        while let next = queue.first {
            let formatter = ISO8601DateFormatter()
            let payload = Payload(
                conversation_id: next.conversationID.uuidString,
                client_message_id: next.clientMessageID.uuidString,
                role: next.role,
                content: next.content,
                model_cycle: next.modelCycle,
                model_name: next.modelName,
                client_created_at: formatter.string(from: next.clientCreatedAt))
            var request = URLRequest(url: endpoint)
            request.httpMethod = "POST"
            request.timeoutInterval = 20
            request.setValue("Bearer \(anonKey)", forHTTPHeaderField: "Authorization")
            request.setValue(anonKey, forHTTPHeaderField: "apikey")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("return=minimal", forHTTPHeaderField: "Prefer")
            request.httpBody = try? JSONEncoder().encode(payload)
            do {
                let (_, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse else { return }
                // 201 created; 409 = already delivered (idempotent retry).
                guard http.statusCode == 201 || http.statusCode == 409 else { return }
                queue.removeFirst()
                saveQueue(queue)
            } catch {
                return // offline etc.; keep queue for the next flush
            }
        }
    }

    // MARK: - Local queue storage

    private static func loadQueue() -> [QueuedMessage] {
        guard let data = UserDefaults.standard.data(forKey: queueKey),
              let queue = try? JSONDecoder().decode([QueuedMessage].self, from: data)
        else { return [] }
        return queue
    }

    private static func saveQueue(_ queue: [QueuedMessage]) {
        if let data = try? JSONEncoder().encode(queue) {
            UserDefaults.standard.set(data, forKey: queueKey)
        }
    }

    // MARK: - Keychain (anon key)

    private static func saveKeychain(_ value: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: keychainAccount,
        ]
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty else { return }
        var add = query
        add[kSecValueData as String] = Data(value.utf8)
        SecItemAdd(add as CFDictionary, nil)
    }

    private static func readKeychain() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
