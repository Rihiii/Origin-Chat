import CryptoKit
import Foundation

/// Downloads on-device ORIGIN models by cycle number from GitHub (public repo)
/// and caches them in Application Support. The bundled cycle154 model is the
/// initial value and fallback, so the app works without any download.
enum ORIGINModelStore {
    static let bundledCycle = 154
    static let manifestURL = URL(string:
        "https://raw.githubusercontent.com/Rihiii/Origin-Chat/main/models/manifest.json")!
    static let catalogURL = URL(string:
        "https://github.com/Rihiii/Origin-Chat/blob/main/docs/models.md")!
    private static let cycleKey = "origin.ondevice.cycle"
    private static let nameKey = "origin.ondevice.name"

    /// Display name of the selected model (e.g. "ORIGIN ASTER 3.76"
    /// for 30M models), nil for plain cycle-number models.
    static var selectedName: String? {
        get { UserDefaults.standard.string(forKey: nameKey) }
        set { UserDefaults.standard.set(newValue, forKey: nameKey) }
    }

    static var selectedCycle: Int {
        get {
            let value = UserDefaults.standard.integer(forKey: cycleKey)
            return value > 0 ? value : bundledCycle
        }
        set { UserDefaults.standard.set(newValue, forKey: cycleKey) }
    }

    static func cachedURL(cycle: Int) -> URL {
        let base = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("origin-models", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("origin-ondevice-cycle\(cycle).bin")
    }

    static func cachedData(cycle: Int) -> Data? {
        try? Data(contentsOf: cachedURL(cycle: cycle), options: .mappedIfSafe)
    }

    private struct Manifest: Decodable {
        struct Entry: Decodable {
            struct Part: Decodable {
                let file: String
                let size: Int
                let sha256: String
            }
            let cycle: Int
            let name: String?
            let size: Int
            let sha256: String
            // Large models (ORIGIN ASTER 30M) are split into parts
            // because a single file exceeds GitHub API limits.
            let parts: [Part]?
        }
        let models: [Entry]
    }

    private static func fail(_ message: String) -> NSError {
        NSError(domain: "ORIGINModelStore", code: 1,
                userInfo: [NSLocalizedDescriptionKey: message])
    }

    private static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// Downloads (or reuses the cache of) the model for `cycle`, verifies its
    /// SHA-256 against the published manifest, and returns its data.
    /// Throws with a user-readable message; the current model is untouched.
    static func fetchModel(cycle: Int) async throws -> Data {
        let (manifestData, manifestResponse) = try await URLSession.shared.data(
            from: manifestURL)
        guard (manifestResponse as? HTTPURLResponse)?.statusCode == 200,
              let manifest = try? JSONDecoder().decode(
                Manifest.self, from: manifestData) else {
            throw fail("モデル一覧を取得できませんでした。通信環境を確認してください。")
        }
        guard let entry = manifest.models.first(where: { $0.cycle == cycle }) else {
            let available = manifest.models.map { String($0.cycle) }
                .joined(separator: "、")
            throw fail("第\(cycle)は配布されていません。配布中の番号: \(available)")
        }
        if let cached = cachedData(cycle: cycle),
           cached.count == entry.size, sha256Hex(cached) == entry.sha256 {
            selectedName = entry.name
            return cached
        }
        var data = Data()
        if let parts = entry.parts, !parts.isEmpty {
            for part in parts {
                let url = URL(string: "https://raw.githubusercontent.com/Rihiii/Origin-Chat/main/models/\(part.file)")!
                let (partData, response) = try await URLSession.shared.data(from: url)
                guard (response as? HTTPURLResponse)?.statusCode == 200,
                      partData.count == part.size,
                      sha256Hex(partData) == part.sha256 else {
                    throw fail("第\(cycle)モデルのダウンロードに失敗しました。")
                }
                data.append(partData)
            }
        } else {
            let url = URL(string: "https://raw.githubusercontent.com/Rihiii/Origin-Chat/main/models/origin-ondevice-cycle\(cycle).bin")!
            let (whole, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                throw fail("第\(cycle)モデルのダウンロードに失敗しました。")
            }
            data = whole
        }
        guard data.count == entry.size, sha256Hex(data) == entry.sha256 else {
            throw fail("ダウンロードした第\(cycle)モデルが壊れています（SHA-256不一致）。")
        }
        try data.write(to: cachedURL(cycle: cycle), options: .atomic)
        selectedName = entry.name
        return data
    }
}
