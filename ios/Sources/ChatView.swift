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
    @FocusState private var inputFocused: Bool

    private let pageBackground = Color(red: 0.055, green: 0.058, blue: 0.07)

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
        HStack(spacing: 9) {
            Button { showSidebar = true } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 19, weight: .medium))
                    .frame(width: 40, height: 42)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("メニュー")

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
                HStack(spacing: 6) {
                    Text(model.title).font(.system(size: 15, weight: .semibold))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(.primary)
                .frame(height: 42)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("モデルを選択")

            Spacer()

            Button {
                messages.removeAll()
                draft = ""
                inputFocused = false
            } label: {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 18))
                    .frame(width: 40, height: 42)
            }
            .accessibilityLabel("新しいチャット")
        }
        .foregroundStyle(.white.opacity(0.94))
        .padding(.horizontal, 12)
        .padding(.top, 2)
        .padding(.bottom, 5)
        .background(.ultraThinMaterial)
        .overlay(alignment: .bottom) {
            Rectangle().fill(.white.opacity(0.07)).frame(height: 0.5)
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
        VStack(spacing: 13) {
            Spacer(minLength: 20)
            Image(systemName: "sparkles")
                .font(.system(size: 25, weight: .medium))
                .foregroundStyle(Color(red: 0.78, green: 0.71, blue: 1))
                .frame(width: 58, height: 58)
                .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 19))
                .overlay(RoundedRectangle(cornerRadius: 19).stroke(.white.opacity(0.1), lineWidth: 1))

            Text("何から始めましょうか？")
                .font(.system(size: 25, weight: .semibold, design: .rounded))
                .multilineTextAlignment(.center)

            Text("ORIGINと一緒に、思考を深めましょう。")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)

            Text(model.subtitle)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
                .padding(.top, 2)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                suggestionButton(
                    title: "考えを深める",
                    detail: "複雑なテーマを整理する",
                    prompt: "複雑なテーマを整理して、重要な論点を一緒に考えてください。"
                )
                suggestionButton(
                    title: "文章をつくる",
                    detail: "自然で伝わる文章にする",
                    prompt: "この文章を自然で伝わりやすい形に整えてください。"
                )
                suggestionButton(
                    title: "アイデアを広げる",
                    detail: "新しい視点を見つける",
                    prompt: "このアイデアを発展させるための新しい視点を提案してください。"
                )
            }
            .frame(maxWidth: 480)
            .padding(.top, 14)

            Spacer(minLength: 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func suggestionButton(title: String, detail: String, prompt: String) -> some View {
        Button {
            draft = prompt
            inputFocused = true
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                Text(detail)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.56))
            }
            .frame(maxWidth: .infinity, minHeight: 66, alignment: .leading)
            .padding(12)
            .background(
                Color.white.opacity(0.045),
                in: RoundedRectangle(cornerRadius: 15, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(.white.opacity(0.09), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }

    private func messageView(_ message: ChatMessage) -> some View {
        Group {
            if message.role == "user" {
                HStack {
                    Spacer(minLength: 42)
                    Text(message.content)
                        .font(.system(size: 15))
                        .lineSpacing(5)
                        .foregroundStyle(.white.opacity(0.96))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(
                            Color.white.opacity(0.105),
                            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
                        )
                        .textSelection(.enabled)
                }
            } else {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color(red: 0.78, green: 0.71, blue: 1))
                        .frame(width: 27, height: 27)
                        .background(.white.opacity(0.07), in: Circle())
                    Text(message.content)
                        .font(.system(size: 15))
                        .lineSpacing(5)
                        .foregroundStyle(.white.opacity(0.94))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var composer: some View {
        VStack(spacing: 7) {
            HStack(alignment: .bottom, spacing: 7) {
                Button { showAttachmentMenu = true } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 19, weight: .medium))
                        .frame(width: 35, height: 38)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("添付")

                TextField("メッセージを送信する", text: $draft, axis: .vertical)
                    .font(.system(size: 15))
                    .lineLimit(1...6)
                    .focused($inputFocused)
                    .padding(.vertical, 9)
                    .submitLabel(.send)
                    .onSubmit(send)

                Button { showVoiceNotice = true } label: {
                    Image(systemName: "mic")
                        .font(.system(size: 19))
                        .frame(width: 33, height: 38)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("音声入力")

                Button(action: send) {
                    Group {
                        if isSending {
                            ProgressView().tint(.black)
                        } else {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 15, weight: .bold))
                        }
                    }
                    .foregroundStyle(.black)
                    .frame(width: 34, height: 34)
                    .background(.white, in: Circle())
                }
                .disabled(isSending || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.55 : 1)
                .padding(.bottom, 2)
                .accessibilityLabel("送信")
            }
            .foregroundStyle(.white.opacity(0.94))
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(.regularMaterial, in: RoundedRectangle(
                cornerRadius: composerExpanded ? 29 : 25, style: .continuous
            ))
            .overlay {
                RoundedRectangle(cornerRadius: composerExpanded ? 29 : 25, style: .continuous)
                    .stroke(.white.opacity(composerExpanded ? 0.2 : 0.13), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.3), radius: composerExpanded ? 22 : 16, y: 7)
            .scaleEffect(composerExpanded ? 1.012 : 1)
            .animation(.spring(response: 0.32, dampingFraction: 0.78), value: composerExpanded)
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.12)
                    .onChanged { _ in
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                            composerExpanded = true
                        }
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                            composerExpanded = inputFocused
                        }
                    }
            )
            .simultaneousGesture(
                TapGesture().onEnded {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                        composerExpanded = true
                    }
                }
            )

            Text("ORIGINは誤った情報を生成する場合があります。重要な内容は確認してください。")
                .font(.system(size: 9))
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 13)
        .padding(.top, 9)
        .padding(.bottom, 8)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle().fill(.white.opacity(0.055)).frame(height: 0.5)
        }
    }

    private var sidebar: some View {
        NavigationStack {
            List {
                Button {
                    messages.removeAll()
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
                        Label("API接続設定", systemImage: "gearshape")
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
        guard !apiBaseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !apiKey.isEmpty else {
            apiError = "先にメニュー ＞ API接続設定から、APIのURLとAPIキーを設定してください。"
            return
        }

        messages.append(ChatMessage(role: "user", content: value))
        draft = ""
        inputFocused = false
        isSending = true

        Task {
            defer { isSending = false }
            do {
                let answer = try await requestCompletion()
                messages.append(ChatMessage(role: "assistant", content: answer))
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
        let payload = CompletionRequest(
            model: model.rawValue,
            messages: messages.map { CompletionMessage(role: $0.role, content: $0.content) },
            max_tokens: 128,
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

private struct APISettingsView: View {
    @Binding var baseURL: String
    @Binding var apiKey: String
    @Environment(\.dismiss) private var dismiss
    @State private var editedURL = ""
    @State private var editedKey = ""

    var body: some View {
        NavigationStack {
            Form {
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
            .navigationTitle("API接続設定")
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
                        dismiss()
                    }
                }
            }
            .onAppear {
                editedURL = baseURL
                editedKey = apiKey
            }
        }
    }
}
