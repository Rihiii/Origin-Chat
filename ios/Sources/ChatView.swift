import SwiftUI
private struct ChatMessage: Identifiable { let id = UUID(); let text: String }
struct ChatView: View {
    @State private var draft = ""
    @State private var messages: [ChatMessage] = []
    @State private var expanded = false
    @State private var showMenu = false
    @State private var showModels = false
    @State private var model = "Origin Architect"
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            Color(red: 0.055, green: 0.058, blue: 0.07).ignoresSafeArea()
            VStack(spacing: 0) {
                header
                ScrollViewReader { proxy in
                    ScrollView {
                        if messages.isEmpty { welcome.frame(maxWidth: .infinity, minHeight: 360).padding(.horizontal, 22) }
                        else {
                            LazyVStack(alignment: .leading, spacing: 23) {
                                ForEach(messages) { message in row(message).id(message.id) }
                                Text("現在は画面プレビューです。AIへの接続はまだ行っていません。").font(.caption2).foregroundStyle(.tertiary).frame(maxWidth: .infinity).padding(.top, 12)
                            }.padding(.horizontal, 22).padding(.top, 25)
                        }
                    }.defaultScrollAnchor(.bottom).onChange(of: messages.count) { _, _ in
                        if let last = messages.last { withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(last.id, anchor: .bottom) } }
                    }
                }
                composer
            }
        }
        .sheet(isPresented: $showMenu) { sidebar }
        .confirmationDialog("モデルを選択", isPresented: $showModels) {
            Button("Origin Architect") { model = "Origin Architect" }
            Button("Origin Oracle（準備中）") {}
            Button("キャンセル", role: .cancel) {}
        }
    }
    private var header: some View {
        HStack(spacing: 8) {
            Button { showMenu = true } label: { Image(systemName: "line.3.horizontal").font(.system(size: 19)).frame(width: 39, height: 40) }.accessibilityLabel("メニュー")
            Button { showModels = true } label: { HStack(spacing: 6) { Text(model).font(.system(size: 15, weight: .semibold)); Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold)) }.frame(height: 40) }
            Spacer()
            Button { messages.removeAll(); draft = "" } label: { Image(systemName: "square.and.pencil").font(.system(size: 18)).frame(width: 39, height: 40) }.accessibilityLabel("新しいチャット")
        }.foregroundStyle(.white.opacity(0.92)).padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 5).background(.ultraThinMaterial).overlay(alignment: .bottom) { Rectangle().fill(.white.opacity(0.06)).frame(height: 0.5) }
    }
    private var welcome: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 30)
            Image(systemName: "sparkles").font(.system(size: 25)).foregroundStyle(Color(red: 0.78, green: 0.71, blue: 1)).frame(width: 58, height: 58).background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 19)).overlay(RoundedRectangle(cornerRadius: 19).stroke(.white.opacity(0.1)))
            Text("今日は何を考えますか？").font(.system(size: 25, weight: .semibold, design: .rounded)).multilineTextAlignment(.center)
            Text("ORIGINと一緒に、思考を深めましょう。").font(.system(size: 13)).foregroundStyle(.secondary)
            VStack(spacing: 9) {
                prompt("考えを深める", "複雑なテーマを整理して、深く考察する")
                prompt("文章をつくる", "伝わりやすく自然な文章を一緒に作成する")
                prompt("アイデアを広げる", "新しい視点や可能性を見つける")
            }.padding(.top, 19)
            Spacer(minLength: 24)
        }
    }
    private func prompt(_ title: String, _ detail: String) -> some View {
        Button { draft = detail; focused = true } label: {
            VStack(alignment: .leading, spacing: 6) { Text(title).font(.system(size: 13, weight: .semibold)); Text(detail).font(.system(size: 11)).foregroundStyle(.secondary) }
                .frame(maxWidth: .infinity, alignment: .leading).padding(15).background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 14)).overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.08)))
        }.buttonStyle(.plain)
    }
    private func row(_ message: ChatMessage) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("U").font(.system(size: 11, weight: .bold)).frame(width: 29, height: 29).background(.white.opacity(0.14), in: Circle())
            Text(message.text).font(.system(size: 15)).lineSpacing(6).frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
        }
    }
    private var composer: some View {
        VStack(spacing: 8) {
            HStack(alignment: .bottom, spacing: 7) {
                Button {} label: { Image(systemName: "plus").font(.system(size: 19)).frame(width: 34, height: 38) }.accessibilityLabel("添付")
                TextField("ORIGINにメッセージを送る", text: $draft, axis: .vertical).font(.system(size: 15)).lineLimit(1...6).focused($focused).padding(.vertical, 9).submitLabel(.send).onSubmit(send)
                Button {} label: { Image(systemName: "mic").font(.system(size: 19)).frame(width: 33, height: 38) }.accessibilityLabel("音声入力")
                Button(action: send) { Image(systemName: "arrow.up").font(.system(size: 15, weight: .bold)).foregroundStyle(.black).frame(width: 34, height: 34).background(.white, in: Circle()) }.disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).opacity(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.55 : 1).padding(.bottom, 2).accessibilityLabel("送信")
            }
            .foregroundStyle(.white.opacity(0.92)).padding(.horizontal, 9).padding(.vertical, 7)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: expanded ? 29 : 25, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: expanded ? 29 : 25, style: .continuous).stroke(.white.opacity(0.14), lineWidth: 1))
            .shadow(color: .black.opacity(0.28), radius: 18, y: 7).scaleEffect(expanded ? 1.015 : 1)
            .animation(.spring(response: 0.32, dampingFraction: 0.76), value: expanded)
            .onLongPressGesture(minimumDuration: 0.12, pressing: { expanded = $0 }, perform: {})
            Text("ORIGINは誤った情報を生成する場合があります。重要な内容は確認してください。").font(.system(size: 9)).foregroundStyle(.tertiary).multilineTextAlignment(.center)
        }.padding(.horizontal, 13).padding(.top, 9).padding(.bottom, 7).background(.ultraThinMaterial)
    }
    private var sidebar: some View {
        NavigationStack {
            List {
                Button { messages.removeAll(); showMenu = false } label: { Label("新しいチャット", systemImage: "square.and.pencil") }
                Label("チャットを検索", systemImage: "magnifyingglass")
                Section("最近") { Text("会話履歴はまだありません").foregroundStyle(.secondary) }
                Section { Label("設定", systemImage: "gearshape") }
            }.navigationTitle("ORIGIN").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .topBarTrailing) { Button("閉じる") { showMenu = false } } }
        }.presentationDetents([.medium, .large])
    }
    private func send() {
        let value = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        messages.append(ChatMessage(text: value)); draft = ""; focused = false
    }
}