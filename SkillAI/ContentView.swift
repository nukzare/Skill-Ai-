import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var api = APIService()
    @State private var inputText: String = ""
    @State private var showSettings: Bool = false

    private let bgColor = Color(red: 0.05, green: 0.05, blue: 0.09)
    private let cardColor = Color(red: 0.11, green: 0.11, blue: 0.17)
    private let accentColor = Color(red: 0.58, green: 0.36, blue: 1.0)

    var body: some View {
        NavigationStack {
            ZStack {
                bgColor.ignoresSafeArea()

                VStack(spacing: 0) {
                    statusBanner

                    if api.messages.isEmpty {
                        emptyStateView
                    } else {
                        chatScrollView
                    }

                    inputBar
                }
            }
            .navigationTitle(api.config?.modelName ?? "Shluzow’s - Skill")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .foregroundColor(.white)
                    }
                }
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button {
                        Task { await api.loadModelFromGitHub() }
                    } label: {
                        Image(systemName: "arrow.clockwise.icloud")
                            .foregroundColor(accentColor)
                    }
                    Button {
                        api.clearChat()
                    } label: {
                        Image(systemName: "trash")
                            .foregroundColor(.gray)
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsSheet(api: api, accentColor: accentColor, bgColor: bgColor, cardColor: cardColor)
            }
            .task {
                await api.loadModelFromGitHub()
            }
        }
    }

    private var statusBanner: some View {
        HStack(spacing: 10) {
            if api.isConnecting {
                ProgressView()
                    .tint(accentColor)
                    .scaleEffect(0.8)
            } else {
                Circle()
                    .fill(api.isOnline ? Color.green : Color.red)
                    .frame(width: 9, height: 9)
            }

            Text(api.statusMessage)
                .font(.caption)
                .foregroundColor(.white.opacity(0.85))
                .lineLimit(1)

            Spacer()

            if !api.isOnline && !api.isConnecting {
                Button("Подгрузить") {
                    Task { await api.loadModelFromGitHub() }
                }
                .font(.caption.bold())
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(accentColor)
                .foregroundColor(.white)
                .cornerRadius(8)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(cardColor)
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "cpu.fill")
                .font(.system(size: 52))
                .foregroundColor(accentColor)

            Text(api.config?.modelName ?? "Shluzow’s - Skill")
                .font(.title2.bold())
                .foregroundColor(.white)

            Text(api.isOnline
                 ? "Модель подгружена онлайн и готова писать игры и код на Python."
                 : "Запусти server_skill.py в Google Colab и нажми «Подгрузить».")
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            if api.isOnline {
                VStack(spacing: 8) {
                    quickPromptButton("Напиши 2D шутер на Pygame")
                    quickPromptButton("Напиши игру Змейка на Python")
                    quickPromptButton("Какая ты модель?")
                }
                .padding(.top, 8)
            }
            Spacer()
        }
    }

    private func quickPromptButton(_ text: String) -> some View {
        Button {
            Task { await api.sendMessage(text) }
        } label: {
            Text(text)
                .font(.subheadline)
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(cardColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(accentColor.opacity(0.4), lineWidth: 1)
                )
                .cornerRadius(12)
        }
    }

    private var chatScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 14) {
                    ForEach(api.messages) { msg in
                        MessageBubble(message: msg, accentColor: accentColor, cardColor: cardColor)
                            .id(msg.id)
                    }

                    if api.isSending {
                        HStack(spacing: 8) {
                            ProgressView().tint(accentColor)
                            Text("Skill пишет код...")
                                .font(.caption)
                                .foregroundColor(.gray)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .id("typing_indicator")
                    }
                }
                .padding(.vertical, 14)
            }
            .onChange(of: api.messages.count) { _ in
                if let lastID = api.messages.last?.id {
                    withAnimation {
                        proxy.scrollTo(lastID, anchor: .bottom)
                    }
                }
            }
            .onChange(of: api.isSending) { sending in
                if sending {
                    withAnimation {
                        proxy.scrollTo("typing_indicator", anchor: .bottom)
                    }
                }
            }
        }
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Запрос для Skill...", text: $inputText, axis: .vertical)
                .lineLimit(1...5)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(cardColor)
                .cornerRadius(18)
                .foregroundColor(.white)

            Button {
                let text = inputText
                inputText = ""
                Task { await api.sendMessage(text) }
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 34))
                    .foregroundColor(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || api.isSending ? .gray : accentColor)
            }
            .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || api.isSending)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(bgColor.overlay(Rectangle().frame(height: 1).foregroundColor(.white.opacity(0.08)), alignment: .top))
    }
}

struct MessageBubble: View {
    let message: ChatMessage
    let accentColor: Color
    let cardColor: Color
    @State private var copiedBlockID: UUID?

    var body: some View {
        HStack {
            if message.role == "user" {
                Spacer(minLength: 40)
                Text(message.content)
                    .font(.body)
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(accentColor)
                    .cornerRadius(16)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(parseBlocks(from: message.content)) { block in
                        if block.isCode {
                            VStack(alignment: .leading, spacing: 0) {
                                HStack {
                                    Text(block.language.isEmpty ? "code" : block.language)
                                        .font(.caption.monospaced())
                                        .foregroundColor(.gray)
                                    Spacer()
                                    Button {
                                        UIPasteboard.general.string = block.text
                                        copiedBlockID = block.id
                                    } label: {
                                        Text(copiedBlockID == block.id ? "Скопировано!" : "Копировать")
                                            .font(.caption.bold())
                                            .foregroundColor(accentColor)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.black.opacity(0.45))

                                ScrollView(.horizontal, showsIndicators: true) {
                                    Text(block.text)
                                        .font(.system(size: 13, design: .monospaced))
                                        .foregroundColor(Color(red: 0.78, green: 0.96, blue: 0.85))
                                        .textSelection(.enabled)
                                        .padding(10)
                                }
                            }
                            .background(Color.black.opacity(0.7))
                            .cornerRadius(10)
                        } else if !block.text.isEmpty {
                            Text(block.text)
                                .font(.body)
                                .foregroundColor(.white)
                                .textSelection(.enabled)
                        }
                    }
                }
                .padding(14)
                .background(cardColor)
                .cornerRadius(16)
                Spacer(minLength: 20)
            }
        }
        .padding(.horizontal, 12)
    }

    private func parseBlocks(from content: String) -> [MessageBlock] {
        let parts = content.components(separatedBy: "```")
        var result: [MessageBlock] = []
        for (index, raw) in parts.enumerated() {
            if index % 2 == 0 {
                let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if !cleaned.isEmpty {
                    result.append(MessageBlock(isCode: false, language: "", text: cleaned))
                }
            } else {
                var lines = raw.components(separatedBy: "\n")
                var lang = ""
                if let first = lines.first, !first.contains(" "), first.count <= 15 {
                    lang = first.trimmingCharacters(in: .whitespacesAndNewlines)
                    lines.removeFirst()
                }
                let code = lines.joined(separator: "\n").trimmingCharacters(in: .newlines)
                result.append(MessageBlock(isCode: true, language: lang, text: code))
            }
        }
        return result
    }
}

struct SettingsSheet: View {
    @ObservedObject var api: APIService
    let accentColor: Color
    let bgColor: Color
    let cardColor: Color
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Онлайн-конфиг на GitHub (Raw URL)") {
                    TextField("[https://raw.githubusercontent.com/](https://raw.githubusercontent.com/)...", text: $api.githubConfigURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .font(.footnote)
                }

                if let cfg = api.config {
                    Section("Загруженная модель") {
                        LabeledContent("Название", value: cfg.modelName)
                        LabeledContent("Версия", value: cfg.version)
                        LabeledContent("Параметры", value: cfg.params)
                        LabeledContent("Сервер", value: cfg.apiURL)
                    }
                }

                Section {
                    Button {
                        Task {
                            await api.loadModelFromGitHub()
                            dismiss()
                        }
                    } label: {
                        HStack {
                            Spacer()
                            Text("Подгрузить модель с GitHub")
                                .bold()
                            Spacer()
                        }
                    }
                    .foregroundColor(accentColor)
                }
            }
            .navigationTitle("Настройки модели")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}
