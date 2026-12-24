import SwiftUI

struct MiniPlayerView: View {
    @EnvironmentObject private var player: PlayerManager
    let themeColor: Color
    let onOpen: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onOpen) {
                HStack(spacing: 12) {
                    coverThumbnail
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(player.currentTrack?.title ?? "未在播放")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(player.currentTrack?.artist ?? "")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.7))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)

            Button {
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
            }

            Button {
                player.next()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 32, height: 32)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            themeColor.opacity(0.55),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.white.opacity(0.14), lineWidth: 1)
        )
    }

    @ViewBuilder
    private var coverThumbnail: some View {
        if let img = player.coverImage {
            Image(uiImage: img)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                Color.white.opacity(0.14)
                Image(systemName: "music.note")
                    .foregroundStyle(.white.opacity(0.8))
            }
        }
    }
}

struct FullPlayerView: View {
    @EnvironmentObject private var player: PlayerManager
    @Environment(\.dismiss) private var dismiss
    let themeColor: Color

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [themeColor, Color.black],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 20) {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    Text(player.currentTrack?.sourceName ?? "CodaLite")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.75))
                    Spacer()
                    Color.clear.frame(width: 24, height: 24)
                }

                coverView
                    .frame(width: 260, height: 260)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .shadow(color: .black.opacity(0.45), radius: 24, y: 12)

                VStack(spacing: 4) {
                    Text(player.currentTrack?.title ?? "未在播放")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(player.currentTrack?.artist ?? "")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                }

                lyricsView
                    .frame(maxHeight: 150)

                progressView

                controlsView
            }
            .padding(24)
        }
    }

    @ViewBuilder
    private var coverView: some View {
        if let img = player.coverImage {
            Image(uiImage: img)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                Color.white.opacity(0.14)
                Image(systemName: "music.note")
                    .font(.system(size: 56))
                    .foregroundStyle(.white.opacity(0.8))
            }
        }
    }

    private var lyricsView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 8) {
                    if player.lyrics.isEmpty {
                        Text("暂无 LRC 歌词")
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.55))
                    } else {
                        ForEach(Array(player.lyrics.enumerated()), id: \.element.id) { idx, line in
                            Text(line.text)
                                .font(idx == player.activeLyricIndex ? .body.weight(.semibold) : .footnote)
                                .foregroundStyle(idx == player.activeLyricIndex ? .white : .white.opacity(0.48))
                                .multilineTextAlignment(.center)
                                .id(idx)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
            if #available(iOS 17.0, *) {
    scrollViewContent // 你的 ScrollView 内部内容
        .onChange(of: player.activeLyricIndex) { _, newIdx in
            // 原有滚动逻辑
        }
} else {
    scrollViewContent
        .onChange(of: player.activeLyricIndex) { newIdx in
            // 原有滚动逻辑
        }
}

                withAnimation(.easeInOut(duration: 0.25)) {
                    proxy.scrollTo(newIdx, anchor: .center)
                }
            }
        }
    }

    private var progressView: some View {
        let total = max(player.duration, 1)
        return VStack(spacing: 6) {
            Slider(
                value: Binding(
                    get: { min(player.currentTime, total) },
                    set: { player.seek(to: $0) }
                ),
                in: 0...total
            )
            .tint(.white)

            HStack {
                Text(formatTime(player.currentTime))
                Spacer()
                Text(formatTime(player.duration))
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.white.opacity(0.7))
        }
    }

    private var controlsView: some View {
        HStack(spacing: 36) {
            Button {
                player.previous()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
            }

            Button {
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(.white)
            }

            Button {
                player.next()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
            }
        }
    }

    private func formatTime(_ sec: TimeInterval) -> String {
        guard sec.isFinite && sec > 0 else { return "00:00" }
        let total = Int(sec)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

struct ImportJSONSheet: View {
    @EnvironmentObject private var player: PlayerManager
    @Environment(\.dismiss) private var dismiss
    @State private var jsonText = """
    [
      {
        "title": "Sample Track",
        "artist": "Demo",
        "audioURL": "[https://www.soundhelix.com/examples/mp3/SoundHelix-Song-2.mp3](https://www.soundhelix.com/examples/mp3/SoundHelix-Song-2.mp3)",
        "lrcText": "[00:01.00]Imported from JSON"
      }
    ]
    """

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                TextEditor(text: $jsonText)
                    .font(.system(.footnote, design: .monospaced))
                    .padding(8)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))

                Button("导入到播放队列") {
                    player.importJSON(text: jsonText)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
            }
            .padding()
            .navigationTitle("导入 JSON 歌单")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}

struct SourcesSheet: View {
    @EnvironmentObject private var player: PlayerManager
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var endpoint = ""

    var body: some View {
        NavigationStack {
            List {
                Section("新增音源") {
                    TextField("名称（如 My Feed）", text: $name)
                    TextField("JSON 接口 URL", text: $endpoint)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                    Button("添加") {
                        guard !endpoint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                        player.addSource(name: name, endpoint: endpoint)
                        name = ""
                        endpoint = ""
                    }
                }

                Section("已配置音源") {
                    ForEach(player.sourceConfigs) { cfg in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(cfg.name).font(.body.weight(.medium))
                                Text(cfg.endpoint.isEmpty ? "未填写 URL" : cfg.endpoint)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { cfg.enabled },
                                set: { _ in player.toggleSource(cfg.id) }
                            ))
                            .labelsHidden()
                        }
                    }
                    .onDelete(perform: player.removeSource)
                }
            }
            .navigationTitle("音源管理")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
