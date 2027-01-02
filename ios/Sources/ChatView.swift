import SwiftUI
import Security

private enum OriginModel: String, CaseIterable, Identifiable {
    case architect = "origin-architect"
    case oracle = "origin-oracle"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .architect: return "ORIGIN Architect"
        case .oracle: return "ORIGIN Oracle"
        }
    }
    var subtitle: String {
        switch self {
        case .architect: return "プログラミング・設計に特化"
        case .oracle: return "会話・長文・深い分析に特化"
        }
    }
}

private struct ChatMessage: Identifiable {
    let id = UUID()
    let role: String
    var content: String
}

/// On-device ORIGIN inference (bundled cycle154 model).
/// Architect/Oracle selection is UI-only for now; both use this model.
private enum OnDeviceEngine {
    private static var runtime: ORIGINOnDeviceRuntime?
    private static var loadedCycle: Int?
    private static let lock = NSLock()

    /// Switches the active model to already-downloaded data.
    static func activate(cycle: Int, data: Data) throws {
        let newRuntime = try ORIGINOnDeviceRuntime(data: data)
        lock.lock()
        defer { lock.unlock() }
        runtime = newRuntime
        loadedCycle = cycle
    }

    static func reply(history: [(role: String, content: String)]) throws -> String {
        lock.lock()
        defer { lock.unlock() }
        let wanted = ORIGINModelStore.selectedCycle
        if runtime == nil || loadedCycle != wanted {
            if let cached = ORIGINModelStore.cachedData(cycle: wanted),
               let loaded = try? ORIGINOnDeviceRuntime(data: cached) {
                runtime = loaded
                loadedCycle = wanted
            } else {
                runtime = try ORIGINOnDeviceRuntime.loadBundled()
                loadedCycle = ORIGINModelStore.bundledCycle
            }
        }
        guard let runtime else {
            throw NSError(domain: "ORIGINOnDevice", code: 3, userInfo: [
                NSLocalizedDescriptionKey: "端末内モデルを読み込めませんでした。"
            ])
        }
        let messages = history.map {
            ORIGINOnDeviceRuntime.Message(role: $0.role, content: $0.content)
        }
        return runtime.generate(messages: messages) { _ in }
    }
}

private struct CompletionRequest: Encodable {
    let model: String
    let messages: [CompletionMessage]
    let max_tokens: Int
    let temperature: Double
    let stream: Bool
}

private struct CompletionMessage: Encodable {
    let role: String
    let content: String
}

private struct CompletionResponse: Decodable {
    struct Choice: Decodable {
        struct Message: Decodable { let content: String }
        let message: Message
    }
    let choices: [Choice]
}

private struct ModelsResponse: Decodable {
    struct ModelInfo: Decodable { let id: String }
    let data: [ModelInfo]
}

private struct APIErrorResponse: Decodable {
    let detail: String?
}

private enum APIKeychain {
    private static let service = "app.origin.chat"
    private static let account = "origin-api-key"

    static func read() -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let value = String(data: data, encoding: .utf8) else { return "" }
        return value
    }

    static func save(_ value: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty,
              let data = value.data(using: .utf8) else { return }
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }
}

struct ChatView: View {
    @AppStorage("origin.api.baseURL") private var apiBaseURL = ""
    @State private var apiKey = APIKeychain.read()
    @State private var draft = ""
    @State private var messages: [ChatMessage] = []
    @State private var model: OriginModel = .architect
    @State private var availableModelIDs: Set<String> = []
    @State private var composerExpanded = false
    @State private var isSending = false
    @State private var showSidebar = false
    @State private var showSettings = false
    @State private var showAttachmentMenu = false
    @State private var showVoiceNotice = false
    @State private var apiError: String?
    @State private var conversationID = UUID()
    @FocusState private var inputFocused: Bool

    private let pageBackground = Color(red: 0.025, green: 0.075, blue: 0.085)

    var body: some View {
        ZStack {
            pageBackground.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                conversation
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            composer
        }
        .sheet(isPresented: $showSidebar) { sidebar }
        .task { await HistorySync.flush() }
        .sheet(isPresented: $showSettings) {
            APISettingsView(baseURL: $apiBaseURL, apiKey: $apiKey)
        }
        .confirmationDialog("添付", isPresented: $showAttachmentMenu, titleVisibility: .visible) {
            Button("写真ライブラリ（準備中）") {}
            Button("ファイル（準備中）") {}
            Button("キャンセル", role: .cancel) {}
        }
        .alert("音声入力", isPresented: $showVoiceNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("音声認識はまだ接続されていません。")
        }
        .alert("ORIGIN API", isPresented: Binding(
            get: { apiError != nil },
            set: { if !$0 { apiError = nil } }
        )) {
            Button("OK", role: .cancel) { apiError = nil }
        } message: {
            Text(apiError ?? "")
        }
        .onChange(of: inputFocused) { _, focused in
            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                composerExpanded = focused
            }
        }
        .onAppear {
            Task { await refreshAvailableModels() }
        }
        .onChange(of: apiBaseURL) { _, _ in
            Task { await refreshAvailableModels() }
        }
        .onChange(of: apiKey) { _, _ in
            Task { await refreshAvailableModels() }
        }
    }

    private var header: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button { showSidebar = true } label: {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color(red: 0.56, green: 0.78, blue: 0.74))
                        .frame(width: 38, height: 40)
                        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 11))
                }
                .accessibilityLabel("メニュー")

                VStack(alignment: .leading, spacing: 4) {
                    Text("ORIGIN SPACE")
                        .font(.system(size: 8, weight: .medium, design: .monospaced))
                        .tracking(2.0)
                        .foregroundStyle(Color(red: 0.48, green: 0.73, blue: 0.68))

                    Menu {
                        ForEach(OriginModel.allCases) { item in
                            Button {
                                withAnimation(.easeInOut(duration: 0.18)) { model = item }
                            } label: {
                                let available = availableModelIDs.contains(item.rawValue)
                                let title = available ? item.title : "\(item.title)（未接続）"
                                if model == item {
                                    Label(title, systemImage: "checkmark")
                                } else {
                                    Text(title)
                                }
                            }
                            .disabled(!availableModelIDs.contains(item.rawValue))
                        }
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "point.3.connected.trianglepath.dotted")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Color(red: 0.48, green: 0.86, blue: 0.76))
                            Text(model.title)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.95))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.45))
                        }
                    }
                    .accessibilityLabel("モデルを選択")
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text("CLIENT")
                        .font(.system(size: 7, weight: .medium, design: .monospaced))
                        .tracking(1.4)
                        .foregroundStyle(.white.opacity(0.34))
                    Text("PREVIEW")
                        .font(.system(size: 8, weight: .medium, design: .monospaced))
                        .tracking(1.1)
                        .foregroundStyle(Color(red: 0.78, green: 0.67, blue: 0.47))
                }

                Button {
                    messages.removeAll()
                    conversationID = UUID()
                    draft = ""
                    inputFocused = false
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Color(red: 0.66, green: 0.88, blue: 0.81))
                        .frame(width: 36, height: 36)
                        .background(Color(red: 0.08, green: 0.19, blue: 0.20), in: RoundedRectangle(cornerRadius: 11))
                        .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color(red: 0.25, green: 0.56, blue: 0.51).opacity(0.35), lineWidth: 1))
                }
                .accessibilityLabel("新しいチャット")
            }
            .padding(.horizontal, 15)
            .padding(.top, 7)
            .padding(.bottom, 10)
        }
        .background(Color(red: 0.035, green: 0.105, blue: 0.115))
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color(red: 0.27, green: 0.52, blue: 0.49).opacity(0.26)).frame(height: 0.5)
        }
    }

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if messages.isEmpty {
                    welcome
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .frame(minHeight: 360)
                        .padding(.horizontal, 22)
                } else {
                    LazyVStack(alignment: .leading, spacing: 22) {
                        ForEach(messages) { message in
                            messageView(message)
                                .id(message.id)
                        }
                        if isSending {
                            HStack(spacing: 9) {
                                ProgressView().tint(.white.opacity(0.75))
                                Text("\(model.title) が考えています…")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 8)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
                    .padding(.bottom, 24)
                }
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: messages.count) { _, _ in
                if let last = messages.last {
                    withAnimation(.easeOut(duration: 0.22)) {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(spacing: 8) {
                Capsule()
                    .fill(Color(red: 0.40, green: 0.84, blue: 0.73))
                    .frame(width: 22, height: 1)
                Text("INTELLIGENCE INTERFACE")
                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                    .tracking(1.8)
                    .foregroundStyle(Color(red: 0.55, green: 0.74, blue: 0.70))
                Spacer()
                Text("01 / 04")
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.27))
            }
            .padding(.top, 24)

            HStack(alignment: .center, spacing: 2) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("思考の、その先へ。")
                        .font(.system(size: 29, weight: .medium, design: .rounded))
                        .tracking(0.3)
                        .foregroundStyle(Color(red: 0.88, green: 0.96, blue: 0.92))
                        .fixedSize(horizontal: false, vertical: true)

                    Text("問いを起点に、知識をつなぎ、まだ見えていない答えへ。")
                        .font(.system(size: 12))
                        .lineSpacing(5)
                        .foregroundStyle(Color(red: 0.58, green: 0.72, blue: 0.69))
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                ZStack {
                    Circle()
                        .stroke(Color(red: 0.30, green: 0.70, blue: 0.63).opacity(0.26), style: StrokeStyle(lineWidth: 1, dash: [3, 5]))
                        .frame(width: 112, height: 112)
                    Circle()
                        .stroke(Color(red: 0.42, green: 0.82, blue: 0.73).opacity(0.34), lineWidth: 1)
                        .frame(width: 83, height: 83)
                        .rotation3DEffect(.degrees(58), axis: (x: 1, y: 0, z: 0))
                    RoundedRectangle(cornerRadius: 23, style: .continuous)
                        .fill(LinearGradient(
                            colors: [Color(red: 0.16, green: 0.40, blue: 0.39), Color(red: 0.04, green: 0.16, blue: 0.18)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                        .overlay(RoundedRectangle(cornerRadius: 23).stroke(Color(red: 0.48, green: 0.85, blue: 0.74).opacity(0.45), lineWidth: 1))
                        .frame(width: 55, height: 55)
                        .rotationEffect(.degrees(45))
                        .shadow(color: Color(red: 0.22, green: 0.78, blue: 0.65).opacity(0.20), radius: 20)
                    Image(systemName: "point.3.connected.trianglepath.dotted")
                        .font(.system(size: 24, weight: .light))
                        .foregroundStyle(Color(red: 0.72, green: 0.96, blue: 0.87))
                }
                .frame(width: 126, height: 138)
                .accessibilityHidden(true)
            }
            .padding(.top, 6)

            HStack(spacing: 7) {
                Text("ORIGIN CONVERSATION ENGINE")
                Text("◆").foregroundStyle(Color(red: 0.46, green: 0.85, blue: 0.73))
                Text("VERSION 0.1 / PREVIEW")
            }
            .font(.system(size: 7, weight: .medium, design: .monospaced))
            .tracking(0.7)
            .foregroundStyle(Color(red: 0.36, green: 0.56, blue: 0.55))

            HStack(spacing: 11) {
                Image(systemName: "point.3.connected.trianglepath.dotted")
                    .font(.system(size: 19))
                    .foregroundStyle(Color(red: 0.48, green: 0.88, blue: 0.77))
                    .frame(width: 42, height: 42)
                    .background(Color(red: 0.07, green: 0.22, blue: 0.22), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 4) {
                    Text("ACTIVE MODULE")
                        .font(.system(size: 7, weight: .medium, design: .monospaced))
                        .tracking(1.2)
                        .foregroundStyle(Color(red: 0.51, green: 0.74, blue: 0.68))
                    Text(model.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(red: 0.88, green: 0.96, blue: 0.92))
                    Text(model.subtitle)
                        .font(.system(size: 9))
                        .foregroundStyle(Color(red: 0.54, green: 0.69, blue: 0.66))
                }
                Spacer(minLength: 2)
                Text("CLIENT\nSELECTED")
                    .font(.system(size: 7, weight: .medium, design: .monospaced))
                    .tracking(0.5)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(Color(red: 0.75, green: 0.68, blue: 0.50))
            }
            .padding(12)
            .background(
                LinearGradient(
                    colors: [Color(red: 0.08, green: 0.22, blue: 0.22), Color(red: 0.045, green: 0.13, blue: 0.16)],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(red: 0.28, green: 0.61, blue: 0.55).opacity(0.28), lineWidth: 1))

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("STARTING POINT")
                        .font(.system(size: 7, weight: .medium, design: .monospaced))
                        .tracking(1.3)
                        .foregroundStyle(Color(red: 0.48, green: 0.68, blue: 0.65))
                    Text("どこから始めますか？")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color(red: 0.85, green: 0.94, blue: 0.90))
                }
                Spacer()
                Text("CHOOSE A DIRECTION ↘")
                    .font(.system(size: 7, design: .monospaced))
                    .tracking(0.4)
                    .foregroundStyle(Color(red: 0.43, green: 0.65, blue: 0.62))
            }
            .padding(.top, 5)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                suggestionButton(
                    title: "考えを深める",
                    detail: "複雑なテーマをほどく",
                    prompt: "複雑なテーマを整理して、重要な論点を一緒に考えてください。"
                )
                suggestionButton(
                    title: "文章を組み立てる",
                    detail: "伝えたいことを形にする",
                    prompt: "この文章を自然で伝わりやすい形に整えてください。"
                )
                suggestionButton(
                    title: "可能性を探る",
                    detail: "新しい視点を見つける",
                    prompt: "このアイデアを異なる視点から発展させる方法を考えてください。"
                )
            }

            Spacer(minLength: 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 20)
    }

    private func suggestionButton(title: String, detail: String, prompt: String) -> some View {
        Button {
            draft = prompt
            inputFocused = true
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("PROMPT / 0\(detail.count % 3 + 1)")
                        .font(.system(size: 7, weight: .medium, design: .monospaced))
                        .tracking(0.7)
                        .foregroundStyle(Color(red: 0.43, green: 0.71, blue: 0.66))
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(Color(red: 0.48, green: 0.82, blue: 0.72))
                }
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color(red: 0.88, green: 0.95, blue: 0.92))
                Text(detail)
                    .font(.system(size: 9))
                    .foregroundStyle(Color(red: 0.55, green: 0.70, blue: 0.67))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
            .padding(10)
            .background(Color(red: 0.055, green: 0.16, blue: 0.17), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(Color(red: 0.28, green: 0.58, blue: 0.53).opacity(0.28), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }

    private func messageView(_ message: ChatMessage) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Rectangle()
                    .fill(message.role == "user" ? Color(red: 0.40, green: 0.84, blue: 0.73) : Color(red: 0.72, green: 0.75, blue: 0.98))
                    .frame(width: 3, height: 13)
                Text(message.role == "user" ? "USER INPUT" : "ORIGIN RESPONSE")
                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                    .tracking(1.1)
                    .foregroundStyle(message.role == "user" ? Color(red: 0.55, green: 0.83, blue: 0.76) : Color(red: 0.72, green: 0.75, blue: 0.98))
            }
            if message.role == "assistant" {
                RichMessageView(content: message.content)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            } else {
                Text(message.content)
                    .font(.system(size: 14))
                    .lineSpacing(6)
                    .foregroundStyle(.white.opacity(0.94))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 0.045, green: 0.13, blue: 0.15), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2)
                .fill(message.role == "user" ? Color(red: 0.40, green: 0.84, blue: 0.73) : Color(red: 0.72, green: 0.75, blue: 0.98))
                .frame(width: 2)
                .padding(.vertical, 13)
        }
    }

    private var composer: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 9) {
                Button { showAttachmentMenu = true } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.88))
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.075), in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.13), lineWidth: 0.8))
                }
                .accessibilityLabel("添付")

                TextField(text: $draft, axis: .vertical) {
                    Text("ORIGINにメッセージ")
                        .foregroundStyle(Color.white.opacity(0.42))
                }
                .font(.system(size: 15))
                .lineLimit(1...5)
                .focused($inputFocused)
                .submitLabel(.send)
                .onSubmit(send)
                .tint(Color(red: 0.48, green: 0.91, blue: 0.80))
                .foregroundStyle(.white.opacity(0.97))
                .frame(minHeight: 36)
                .padding(.vertical, 5)

                Button { showVoiceNotice = true } label: {
                    Image(systemName: "mic")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.82))
                        .frame(width: 34, height: 36)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("音声入力")

                Button(action: send) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color(red: 0.025, green: 0.105, blue: 0.095))
                        .frame(width: 38, height: 38)
                        .background(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.61, green: 0.96, blue: 0.84),
                                    Color(red: 0.34, green: 0.79, blue: 0.69)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: Circle()
                        )
                        .overlay(Circle().stroke(Color.white.opacity(0.30), lineWidth: 0.8))
                        .shadow(
                            color: Color(red: 0.30, green: 0.85, blue: 0.72).opacity(0.24),
                            radius: 9,
                            y: 2
                        )
                }
                .disabled(isSending || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.48 : 1)
                .accessibilityLabel("送信")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
        }
        .modifier(OriginLiquidGlassSurface())
        .animation(.spring(response: 0.34, dampingFraction: 0.80), value: composerExpanded)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.16)
                .onChanged { _ in
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.80)) {
                        composerExpanded = true
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.80)) {
                        composerExpanded = inputFocused
                    }
                }
        )
        .padding(.horizontal, 13)
        .padding(.top, 10)
        .padding(.bottom, 9)
        .background(Color.clear)
    }

    private var sidebar: some View {
        NavigationStack {
            List {
                Button {
                    messages.removeAll()
                    conversationID = UUID()
                    draft = ""
                    inputFocused = false
                    showSidebar = false
                } label: {
                    Label("新しいチャット", systemImage: "square.and.pencil")
                }
                Section("最近") {
                    if messages.isEmpty {
                        Text("会話履歴はまだありません").foregroundStyle(.secondary)
                    } else {
                        Text(messages.first(where: { $0.role == "user" })?.content ?? "新しい会話")
                            .lineLimit(2)
                    }
                }
                Section {
                    Button {
                        showSidebar = false
                        showSettings = true
                    } label: {
                        Label("設定（モデル番号・API接続）", systemImage: "gearshape")
                    }
                }
            }
            .navigationTitle("ORIGIN")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("閉じる") { showSidebar = false }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func send() {
        let value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, !isSending else { return }

        messages.append(ChatMessage(role: "user", content: value))
        HistorySync.record(conversationID: conversationID, role: "user", content: value,
                           modelCycle: ORIGINModelStore.selectedCycle, modelName: model.rawValue)
        draft = ""
        inputFocused = false
        isSending = true
        let history = messages.map { (role: $0.role, content: $0.content) }

        Task {
            defer { isSending = false }
            do {
                let answer = try await Task.detached(priority: .userInitiated) {
                    try OnDeviceEngine.reply(history: history)
                }.value
                let text = answer.trimmingCharacters(in: .whitespacesAndNewlines)
                let replyText = text.isEmpty ? "うまく答えられませんでした。もう一度聞いてみてください。" : text
                messages.append(ChatMessage(role: "assistant", content: replyText))
                HistorySync.record(conversationID: conversationID, role: "assistant", content: replyText,
                                   modelCycle: ORIGINModelStore.selectedCycle, modelName: model.rawValue)
            } catch {
                apiError = error.localizedDescription
            }
        }
    }

    @MainActor
    private func refreshAvailableModels() async {
        let base = apiBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !base.isEmpty, !apiKey.isEmpty,
              let url = URL(string: base + "/v1/models") else {
            availableModelIDs = []
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode) else {
                availableModelIDs = []
                return
            }
            let result = try JSONDecoder().decode(ModelsResponse.self, from: data)
            availableModelIDs = Set(result.data.map(\.id))
            if !availableModelIDs.contains(model.rawValue) {
                model = .architect
            }
        } catch {
            availableModelIDs = []
        }
    }

    private func requestCompletion() async throws -> String {
        let base = apiBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: base + "/v1/chat/completions") else {
            throw NSError(domain: "OriginAPI", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "API URLが正しくありません。"
            ])
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 180
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let renderingGuide = CompletionMessage(
            role: "system",
            content: """
            ORIGINの回答表示ガイド:
            - 数式はLaTeXで記述し、インラインは $...$ または \\( ... \\)、独立した式は $$...$$ または \\[...\\] を使う。
            - 比較・推移・数値変化など、視覚化が理解を助ける場合だけ、次のJSONコードブロックを使う。
              グラフ: ```chart の後に { "type":"line" または "bar", "title":"タイトル", "xLabel":"横軸", "yLabel":"縦軸", "data":[{"label":"項目","value":数値}] } を記述し、最後に ``` で閉じる。
              進捗: ```progress の後に { "value":0から100, "label":"進捗名", "detail":"補足", "style":"ring" または "bar" } を記述し、最後に ``` で閉じる。
            - 進捗値やグラフ数値は、会話中で根拠がある場合だけ表示し、推測で作らない。
            - 見出し、箇条書き、表、コードブロックはMarkdownを使い、簡潔で読みやすく構成する。
            - 視覚化が不要な回答では通常の文章を使い、グラフや進捗カードを無理に追加しない。
            """
        )
        let payload = CompletionRequest(
            model: model.rawValue,
            messages: [renderingGuide] + messages.map { CompletionMessage(role: $0.role, content: $0.content) },
            max_tokens: 3072,
            temperature: 0.7,
            stream: false
        )
        request.httpBody = try JSONEncoder().encode(payload)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw NSError(domain: "OriginAPI", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "APIサーバーから有効な応答がありません。"
            ])
        }
        guard (200...299).contains(http.statusCode) else {
            let detail = (try? JSONDecoder().decode(APIErrorResponse.self, from: data).detail)
                ?? "HTTP \(http.statusCode)"
            throw NSError(domain: "OriginAPI", code: http.statusCode, userInfo: [
                NSLocalizedDescriptionKey: detail
            ])
        }
        let decoded = try JSONDecoder().decode(CompletionResponse.self, from: data)
        guard let answer = decoded.choices.first?.message.content, !answer.isEmpty else {
            throw NSError(domain: "OriginAPI", code: 3, userInfo: [
                NSLocalizedDescriptionKey: "モデルから空の応答が返されました。"
            ])
        }
        return answer
    }
}


/// Uses Apple's system Liquid Glass on iOS 26 and later.
/// Earlier supported OS versions retain a native system material fallback.
private struct OriginLiquidGlassSurface: ViewModifier {
    func body(content: Content) -> some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content.glassEffect(
                .regular.interactive(),
                in: RoundedRectangle(cornerRadius: 27, style: .continuous)
            )
        } else {
            content.background(
                .ultraThinMaterial,
                in: RoundedRectangle(cornerRadius: 27, style: .continuous)
            )
        }
#else
        if false {
            content
        } else {
            content.background(
                .ultraThinMaterial,
                in: RoundedRectangle(cornerRadius: 27, style: .continuous)
            )
        }
#endif
    }
}

private struct APISettingsView: View {
    @Binding var baseURL: String
    @Binding var apiKey: String
    @Environment(\.dismiss) private var dismiss
    @State private var editedURL = ""
    @State private var editedKey = ""
    @State private var cycleText = ""
    @State private var currentCycle = ORIGINModelStore.selectedCycle
    @State private var modelStatus: String?
    @State private var isDownloading = false
    @State private var editedSupabaseURL = ""
    @State private var editedAnonKey = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("端末内モデル") {
                    Text("現在使用中: \(ORIGINModelStore.selectedName ?? "第\(currentCycle)サイクル")（番号 \(currentCycle)）")
                    HStack {
                        TextField("モデル番号（例: 157）", text: $cycleText)
                            .keyboardType(.numberPad)
                        Button(isDownloading ? "取得中…" : "このモデルを使う") {
                            applyModel()
                        }
                        .disabled(isDownloading || Int(cycleText) == nil)
                    }
                    Link("優秀モデル一覧と能力を見る", destination: ORIGINModelStore.catalogURL)
                    if let modelStatus {
                        Text(modelStatus).font(.footnote).foregroundStyle(.secondary)
                    }
                    Text("番号を入力すると、そのモデルをダウンロードして以降の生成に使います。ダウンロード済みは再利用されます。同梱の第154は初期値です。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("履歴保存（Supabase）") {
                    TextField("https://wxwcirlohijvzsxyrwpt.supabase.co", text: $editedSupabaseURL)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                    SecureField("anon key（公開用キー）", text: $editedAnonKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Text("会話履歴をSupabaseへ保存し、学習の振り返りに使います。anon keyは保存のみ可能で、履歴を読むことはできません。シークレットキーは入れないでください。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("ORIGIN API") {
                    TextField("https://api.example.com", text: $editedURL)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                    SecureField("org_live_...", text: $editedKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section {
                    Text("APIキーはiOSのKeychainに保存されます。サーバー側でArchitectとOracleそれぞれのチェックポイントを設定してください。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        baseURL = editedURL.trimmingCharacters(in: .whitespacesAndNewlines)
                        apiKey = editedKey.trimmingCharacters(in: .whitespacesAndNewlines)
                        APIKeychain.save(apiKey)
                        HistorySync.supabaseURL = editedSupabaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
                        HistorySync.anonKey = editedAnonKey.trimmingCharacters(in: .whitespacesAndNewlines)
                        Task { await HistorySync.flush() }
                        dismiss()
                    }
                }
            }
            .onAppear {
                editedURL = baseURL
                editedKey = apiKey
                currentCycle = ORIGINModelStore.selectedCycle
                cycleText = String(currentCycle)
                editedSupabaseURL = HistorySync.supabaseURL
                editedAnonKey = HistorySync.anonKey
            }
        }
    }

    private func applyModel() {
        guard let cycle = Int(cycleText) else { return }
        isDownloading = true
        let previousName = ORIGINModelStore.selectedName
        modelStatus = "第\(cycle)モデルを取得しています…"
        Task {
            defer { isDownloading = false }
            do {
                let data = try await ORIGINModelStore.fetchModel(cycle: cycle)
                try OnDeviceEngine.activate(cycle: cycle, data: data)
                ORIGINModelStore.selectedCycle = cycle
                currentCycle = cycle
                modelStatus = "\(ORIGINModelStore.selectedName ?? "第\(cycle)モデル")に切り替えました。"
            } catch {
                ORIGINModelStore.selectedName = previousName
                modelStatus = error.localizedDescription
                    + " 現在のモデル（第\(currentCycle)）のままです。"
            }
        }
    }
}
