import SwiftUI
import Charts
import SwiftMath
import UIKit

private enum RichBlock: Identifiable {
    case paragraph(String)
    case displayMath(String)
    case code(String)
    case chart(OriginChartPayload)
    case progress(OriginProgressPayload)

    var id: String {
        switch self {
        case .paragraph(let value): return "p-\(value.hashValue)"
        case .displayMath(let value): return "m-\(value.hashValue)"
        case .code(let value): return "c-\(value.hashValue)"
        case .chart(let value): return "g-\(value.title)-\(value.data.count)"
        case .progress(let value): return "r-\(value.label)-\(value.value)"
        }
    }
}

private struct OriginChartPayload: Decodable {
    struct Datum: Decodable, Identifiable {
        let label: String
        let value: Double
        var id: String { "\(label)-\(value)" }
    }
    let type: String
    let title: String
    let xLabel: String?
    let yLabel: String?
    let data: [Datum]
}

private struct OriginProgressPayload: Decodable {
    let value: Double
    let label: String
    let detail: String?
    let style: String?
}

struct RichMessageView: View {
    let content: String

    private var blocks: [RichBlock] { Self.parse(content) }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            ForEach(blocks) { block in
                switch block {
                case .paragraph(let text):
                    MarkdownParagraphView(text: text)
                case .displayMath(let latex):
                    MathFormulaView(latex: latex, display: true, fontSize: 25)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.08), lineWidth: 1))
                case .code(let source):
                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(source)
                            .font(.system(size: 12, weight: .regular, design: .monospaced))
                            .foregroundStyle(Color(red: 0.78, green: 0.91, blue: 0.87))
                            .textSelection(.enabled)
                            .padding(12)
                    }
                    .background(Color.black.opacity(0.30), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.07), lineWidth: 1))
                case .chart(let chart):
                    OriginChartCard(payload: chart)
                case .progress(let progress):
                    OriginProgressCard(payload: progress)
                }
            }
        }
    }

    private static func parse(_ source: String) -> [RichBlock] {
        let lines = source.components(separatedBy: .newlines)
        var result: [RichBlock] = []
        var paragraph: [String] = []
        var index = 0

        func flushParagraph() {
            let value = paragraph.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty { result.append(.paragraph(value)) }
            paragraph.removeAll()
        }

        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                flushParagraph()
                let language = String(trimmed.dropFirst(3)).lowercased().trimmingCharacters(in: .whitespaces)
                index += 1
                var body: [String] = []
                while index < lines.count && !lines[index].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                    body.append(lines[index])
                    index += 1
                }
                if index < lines.count { index += 1 }
                let raw = body.joined(separator: "\n")
                if language == "chart", let data = raw.data(using: .utf8), let payload = try? JSONDecoder().decode(OriginChartPayload.self, from: data), !payload.data.isEmpty {
                    result.append(.chart(payload))
                } else if language == "progress", let data = raw.data(using: .utf8), let payload = try? JSONDecoder().decode(OriginProgressPayload.self, from: data) {
                    result.append(.progress(payload))
                } else {
                    result.append(.code(raw))
                }
                continue
            }

            if trimmed == "$$" || trimmed.hasPrefix("$$") {
                flushParagraph()
                var math = trimmed == "$$" ? [] : [String(trimmed.dropFirst(2))]
                if trimmed != "$" {
                    math[0] = math[0].replacingOccurrences(of: "$", with: "")
                }
                index += 1
                if trimmed != "$$" && trimmed.hasSuffix("$$") {
                    result.append(.displayMath(math.joined(separator: "\n")))
                    continue
                }
                while index < lines.count && !lines[index].contains("$$") {
                    math.append(lines[index])
                    index += 1
                }
                if index < lines.count {
                    let closing = lines[index].replacingOccurrences(of: "$$", with: "")
                    if !closing.isEmpty { math.append(closing) }
                    index += 1
                }
                result.append(.displayMath(math.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)))
                continue
            }

            if trimmed.hasPrefix("\\[") {
                flushParagraph()
                var math = [String(trimmed.dropFirst(2))]
                if math[0].hasSuffix("\\]") {
                    math[0] = String(math[0].dropLast(2))
                    result.append(.displayMath(math[0]))
                    index += 1
                    continue
                }
                index += 1
                while index < lines.count && !lines[index].contains("\\]") {
                    math.append(lines[index])
                    index += 1
                }
                if index < lines.count {
                    let closing = lines[index].replacingOccurrences(of: "\\]", with: "")
                    if !closing.isEmpty { math.append(closing) }
                    index += 1
                }
                result.append(.displayMath(math.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)))
                continue
            }

            if trimmed.isEmpty {
                flushParagraph()
            } else {
                paragraph.append(line)
            }
            index += 1
        }
        flushParagraph()
        return result
    }
}

private struct MarkdownParagraphView: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ForEach(Array(text.components(separatedBy: .newlines).enumerated()), id: \.offset) { _, line in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty {
                    EmptyView()
                } else if trimmed.hasPrefix("### ") {
                    InlineRichText(text: String(trimmed.dropFirst(4)), size: 15, weight: .semibold, color: Color(red: 0.72, green: 0.91, blue: 0.85))
                        .padding(.top, 4)
                } else if trimmed.hasPrefix("## ") {
                    InlineRichText(text: String(trimmed.dropFirst(3)), size: 18, weight: .semibold, color: Color(red: 0.80, green: 0.95, blue: 0.89))
                        .padding(.top, 5)
                } else if trimmed.hasPrefix("# ") {
                    InlineRichText(text: String(trimmed.dropFirst(2)), size: 22, weight: .bold, color: Color(red: 0.86, green: 0.98, blue: 0.92))
                        .padding(.top, 5)
                } else if trimmed.hasPrefix("> ") {
                    InlineRichText(text: String(trimmed.dropFirst(2)), size: 13, weight: .regular, color: Color(red: 0.68, green: 0.82, blue: 0.79))
                        .padding(.leading, 11)
                        .overlay(alignment: .leading) { RoundedRectangle(cornerRadius: 2).fill(Color(red: 0.37, green: 0.78, blue: 0.68)).frame(width: 2) }
                } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Circle().fill(Color(red: 0.40, green: 0.82, blue: 0.72)).frame(width: 4, height: 4)
                        InlineRichText(text: String(trimmed.dropFirst(2)), size: 14, weight: .regular, color: .white.opacity(0.93))
                    }
                } else if let dot = trimmed.firstIndex(of: "."), Int(trimmed[..<dot]) != nil {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(String(trimmed[...dot])).font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundStyle(Color(red: 0.46, green: 0.83, blue: 0.74))
                        InlineRichText(text: String(trimmed[trimmed.index(after: dot)...]).trimmingCharacters(in: .whitespaces), size: 14, weight: .regular, color: .white.opacity(0.93))
                    }
                } else if trimmed.hasPrefix("---") {
                    Rectangle().fill(Color.white.opacity(0.12)).frame(height: 1).padding(.vertical, 5)
                } else {
                    InlineRichText(text: line, size: 14, weight: .regular, color: .white.opacity(0.93))
                }
            }
        }
    }
}

private struct InlineRichText: View {
    let text: String
    let size: CGFloat
    let weight: Font.Weight
    let color: Color

    private enum Token: Identifiable {
        case word(String)
        case math(String)
        var id: String {
            switch self {
            case .word(let value): return "w-\(value.hashValue)"
            case .math(let value): return "m-\(value.hashValue)"
            }
        }
    }

    private var tokens: [Token] {
        let pattern = #"(\\\(.+?\\\)|\$.+?\$)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [.word(text)] }
        let ns = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        var pieces: [Token] = []
        var cursor = 0
        for match in matches {
            if match.range.location > cursor {
                pieces += Self.words(ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor)))
            }
            let raw = ns.substring(with: match.range)
            let latex = raw.hasPrefix("$") ? String(raw.dropFirst().dropLast()) : String(raw.dropFirst(2).dropLast(2))
            pieces.append(.math(latex))
            cursor = match.range.location + match.range.length
        }
        if cursor < ns.length { pieces += Self.words(ns.substring(from: cursor)) }
        return pieces.isEmpty ? [.word(text)] : pieces
    }

    private static func words(_ value: String) -> [Token] {
        var result: [Token] = []
        var buffer = ""
        var count = 0
        func flush(_ suffix: String = "") {
            if !buffer.isEmpty {
                result.append(.word(buffer + suffix))
                buffer = ""
                count = 0
            }
        }
        for character in value {
            if character.isWhitespace {
                flush(String(character))
                continue
            }
            buffer.append(character)
            count += 1
            // Japanese and other unspaced text must wrap instead of overflowing the chat width.
            if count >= 10 { flush() }
        }
        flush()
        return result
    }

    var body: some View {
        if !tokens.contains(where: { if case .math = $0 { return true }; return false }) {
            Text(Self.markdown(text))
                .font(.system(size: size, weight: weight))
                .foregroundStyle(color)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            InlineFlowLayout(spacing: 2, lineSpacing: 4) {
                ForEach(Array(tokens.enumerated()), id: \.offset) { _, token in
                    switch token {
                    case .word(let value):
                        Text(Self.markdown(value))
                            .font(.system(size: size, weight: weight))
                            .foregroundStyle(color)
                            .fixedSize()
                    case .math(let latex):
                        MathFormulaView(latex: latex, display: false, fontSize: size + 1)
                    }
                }
            }
        }
    }

    private static func markdown(_ source: String) -> AttributedString {
        (try? AttributedString(markdown: source, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(source)
    }
}

private struct InlineFlowLayout: Layout {
    var spacing: CGFloat = 3
    var lineSpacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let limit = proposal.width ?? 320
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > limit {
                widest = max(widest, x - spacing)
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        widest = max(widest, x > 0 ? x - spacing : 0)
        return CGSize(width: min(limit, widest), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

private struct MathFormulaView: UIViewRepresentable {
    let latex: String
    let display: Bool
    let fontSize: CGFloat

    func makeUIView(context: Context) -> MTMathUILabel {
        let label = MTMathUILabel()
        label.backgroundColor = .clear
        label.textColor = UIColor(red: 0.84, green: 0.96, blue: 0.91, alpha: 1)
        label.fontSize = fontSize
        label.labelMode = display ? .display : .text
        label.displayErrorInline = true
        label.contentInsets = .zero
        return label
    }

    func updateUIView(_ uiView: MTMathUILabel, context: Context) {
        uiView.latex = latex
        uiView.fontSize = fontSize
        uiView.labelMode = display ? .display : .text
        uiView.textColor = UIColor(red: 0.84, green: 0.96, blue: 0.91, alpha: 1)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: MTMathUILabel, context: Context) -> CGSize? {
        let width = proposal.width ?? 280
        uiView.preferredMaxLayoutWidth = width
        return uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
    }
}

private struct OriginChartCard: View {
    let payload: OriginChartPayload

    private var isBar: Bool { payload.type.lowercased() == "bar" }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: isBar ? "chart.bar.fill" : "chart.xyaxis.line")
                    .foregroundStyle(Color(red: 0.48, green: 0.88, blue: 0.77))
                Text(payload.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white.opacity(0.94))
            }
            Chart(payload.data) { item in
                if isBar {
                    BarMark(x: .value(payload.xLabel ?? "項目", item.label), y: .value(payload.yLabel ?? "値", item.value))
                        .foregroundStyle(Color(red: 0.35, green: 0.78, blue: 0.69).gradient)
                        .cornerRadius(5)
                } else {
                    LineMark(x: .value(payload.xLabel ?? "項目", item.label), y: .value(payload.yLabel ?? "値", item.value))
                        .foregroundStyle(Color(red: 0.43, green: 0.84, blue: 0.75))
                        .lineStyle(StrokeStyle(lineWidth: 2.5))
                    PointMark(x: .value(payload.xLabel ?? "項目", item.label), y: .value(payload.yLabel ?? "値", item.value))
                        .foregroundStyle(Color(red: 0.70, green: 0.96, blue: 0.86))
                }
            }
            .chartYAxis { AxisMarks(position: .leading) }
            .chartXAxisLabel(payload.xLabel ?? "")
            .chartYAxisLabel(payload.yLabel ?? "")
            .frame(height: 190)
        }
        .padding(14)
        .background(Color(red: 0.055, green: 0.15, blue: 0.16), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(red: 0.36, green: 0.70, blue: 0.63).opacity(0.22), lineWidth: 1))
    }
}

private struct OriginProgressCard: View {
    let payload: OriginProgressPayload

    private var progress: Double { min(max(payload.value, 0), 100) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(payload.label).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white.opacity(0.95))
                    if let detail = payload.detail, !detail.isEmpty {
                        Text(detail).font(.system(size: 11)).foregroundStyle(.white.opacity(0.58))
                    }
                }
                Spacer(minLength: 8)
                if payload.style == "bar" {
                    Text("\(Int(progress.rounded()))%").font(.system(size: 22, weight: .bold, design: .rounded)).foregroundStyle(Color(red: 0.65, green: 0.94, blue: 0.83))
                } else {
                    ZStack {
                        Circle().stroke(Color.white.opacity(0.10), lineWidth: 7)
                        Circle().trim(from: 0, to: progress / 100).stroke(AngularGradient(colors: [Color(red: 0.32, green: 0.72, blue: 0.66), Color(red: 0.70, green: 0.96, blue: 0.83)], center: .center), style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90))
                        Text("\(Int(progress.rounded()))").font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    }
                    .frame(width: 58, height: 58)
                }
            }
            if payload.style == "bar" {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.10))
                        Capsule().fill(LinearGradient(colors: [Color(red: 0.31, green: 0.72, blue: 0.65), Color(red: 0.66, green: 0.94, blue: 0.82)], startPoint: .leading, endPoint: .trailing))
                            .frame(width: proxy.size.width * progress / 100)
                    }
                }
                .frame(height: 9)
            }
        }
        .padding(14)
        .background(Color(red: 0.055, green: 0.15, blue: 0.16), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(red: 0.36, green: 0.70, blue: 0.63).opacity(0.22), lineWidth: 1))
    }
}
