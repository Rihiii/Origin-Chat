import SwiftUI

private struct ChatMessage: Identifiable {
    let id = UUID()
    let text: String
}

struct ChatView: View {
    @State private var draft = ""
    @State private var messages: [ChatMessage] = []
    @State private var composerExpanded = false
    @State private var showSidebar = false
    @State private var showModelPicker = false
    @State private var showAttachmentMenu = false
    @State private var showVoiceNotice = false
    @State private var showSettings = false
    @State private var searchText = ""
    @State private var model = "Origin Architect"
    @FocusState private var inputFocused: Bool

    private let pageBackground = Color(red: 0.055, green: 0.058, blue: 0.07)

    var body: some View {
        ZStack {
            pageBackground.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                conversation
                composer
            }
        }
        .sheet(isPresented: $showSidebar) { sidebar }
        .sheet(isPresented: $showSettings) { settingsSheet }
        .confirmationDialog("モデルを選択", isPresented: $showModelPicker, titleVisibility: .visible) {
            Button("Origin Architect") { model = "Origin Architect" }
            Button("Origin Oracle（準備中）") {}
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("現在は画面プレビュー用のモデル選択です。")
        }
        .confirmationDialog("添付", isPresented: $showAttachmentMenu, titleVisibility: .visible) {
            Button("写真ライブラリ（準備中）") {}
            Button("ファイル（準備中）") {}
            Button("キャンセル", role: .cancel) {}
        }
        .alert("音声入力", isPresented: $showVoiceNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("音声入力はUIのみ実装されています。音声認識機能は後の段階で追加します。")
        }
        .onChange(of: inputFocused) { _, isFocused in
            withAnimation(.spring(response: 0.30, dampingFraction: 0.78)) {
                composerExpanded = isFocused
            }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Button { showSidebar = true } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 19, weight: .medium))
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("メニュー")

            Button { showModelPicker = true } label: {
                HStack(spacing: 6) {
                    Text(model).font(.system(size: 15, weight: .semibold))
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 4)
                .frame(height: 40)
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
                    .frame(width: 40, height: 40)
            }
            .accessibilityLabel("新しいチャット")
        }
        .foregroundStyle(.white.opacity(0.92))
        .padding(.horizontal, 12)
        .padding(.top, 3)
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
                        .frame(maxWidth: .infinity, minHeight: 390)
                        .padding(.horizontal, 22)
                } else {
                    LazyVStack(alignment: .trailing, spacing: 22) {
                        ForEach(messages) { message in
                            userMessage(message)
                                .id(message.id)
                        }
                        Text("現在は画面プレビューです。AIへの接続はまだ行っていません。")
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 12)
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
        VStack(spacing: 12) {
            Spacer(minLength: 30)
            Image(systemName: "sparkles")
                .font(.system(size: 25, weight: .medium))
                .foregroundStyle(Color(red: 0.78, green: 0.71, blue: 1))
                .frame(width: 58, height: 58)
                .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 19))
                .overlay(RoundedRectangle(cornerRadius: 19).stroke(.white.opacity(0.1), lineWidth: 1))

            Text("今日は何を考えますか？")
                .font(.system(size: 25, weight: .semibold, design: .rounded))
                .multilineTextAlignment(.center)

            Text("ORIGINと一緒に、思考を深めましょう。")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)

            VStack(spacing: 9) {
                prompt("考えを深める", "複雑なテーマを整理して、深く考察する")
                prompt("文章をつくる", "伝わりやすく自然な文章を一緒に作成する")
                prompt("アイデアを広げる", "新しい視点や可能性を見つける")
            }
            .padding(.top, 19)
            Spacer(minLength: 24)
        }
    }

    private func prompt(_ title: String, _ detail: String) -> some View {
        Button {
            draft = detail
            inputFocused = true
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(15)
            .background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.08)))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    private func userMessage(_ message: ChatMessage) -> some View {
        HStack {
            Spacer(minLength: 42)
            Text(message.text)
                .font(.system(size: 15))
                .lineSpacing(5)
                .foregroundStyle(.white.opacity(0.96))
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .background(Color.white.opacity(0.105), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private var composer: some View {
        VStack(spacing: 8) {
            HStack(alignment: .bottom, spacing: 7) {
                Button { showAttachmentMenu = true } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 19, weight: .medium))
                        .frame(width: 35, height: 38)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("添付")

                TextField("ORIGINにメッセージを送る", text: $draft, axis: .vertical)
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
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 34, height: 34)
                        .background(.white, in: Circle())
                }
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.55 : 1)
                .padding(.bottom, 2)
                .accessibilityLabel("送信")
            }
            .foregroundStyle(.white.opacity(0.93))
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: composerExpanded ? 29 : 25, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: composerExpanded ? 29 : 25, style: .continuous)
                    .stroke(.white.opacity(composerExpanded ? 0.19 : 0.13), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.28), radius: composerExpanded ? 22 : 16, y: 7)
            .scaleEffect(composerExpanded ? 1.015 : 1)
            .animation(.spring(response: 0.30, dampingFraction: 0.78), value: composerExpanded)
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.12)
                    .onChanged { _ in
                        withAnimation(.spring(response: 0.30, dampingFraction: 0.78)) {
                            composerExpanded = true
                        }
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.30, dampingFraction: 0.78)) {
                            composerExpanded = inputFocused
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
        .padding(.bottom, 7)
        .background(.ultraThinMaterial)
    }

    private var sidebar: some View {
        NavigationStack {
            List {
                Button {
                    messages.removeAll()
                    draft = ""
                    showSidebar = false
                } label: {
                    Label("新しいチャット", systemImage: "square.and.pencil")
                }

                NavigationLink {
                    searchView
                } label: {
                    Label("チャットを検索", systemImage: "magnifyingglass")
                }

                Section("最近") {
                    Text("会話履歴はまだありません")
                        .foregroundStyle(.secondary)
                }

                Section {
                    Button {
                        showSidebar = false
                        showSettings = true
                    } label: {
                        Label("設定", systemImage: "gearshape")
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
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var searchView: some View {
        VStack(spacing: 18) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("チャットを検索", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.tertiary)
                    }
                    .accessibilityLabel("検索文字を消去")
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 13))

            Spacer()
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 27))
                .foregroundStyle(.secondary)
            Text("検索できる履歴はまだありません")
                .font(.headline)
            Text("このプレビューでは会話履歴を保存していません。履歴保存と検索は後の段階で実装します。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
            Spacer()
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("チャットを検索")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var settingsSheet: some View {
        NavigationStack {
            List {
                Section("アプリ") {
                    LabeledContent("バージョン", value: "UI Preview")
                    LabeledContent("接続状態", value: "未接続")
                }
                Section("モデル") {
                    LabeledContent("選択中", value: model)
                    Text("モデルの切り替えとAPI接続は、AI本体のAPI完成後に実装します。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("閉じる") { showSettings = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func send() {
        let value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        messages.append(ChatMessage(text: value))
        draft = ""
        inputFocused = false
    }
}
