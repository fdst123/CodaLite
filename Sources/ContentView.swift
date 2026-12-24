import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var player: PlayerManager
    @State private var query = ""
    @State private var searchResults: [Track] = []
    @State private var isSearching = false
    @State private var showPlayer = false
    @State private var showImport = false
    @State private var showSources = false

    private var themeColor: Color {
        ColorExtractor.extractDominantColor(from: player.coverImage)
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                LinearGradient(
                    colors: [themeColor.opacity(0.75), Color.black],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        searchBar

                        if isSearching {
                            ProgressView("正在聚合搜索...")
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.vertical, 12)
                        } else if !searchResults.isEmpty {
                            sectionHeader("搜索结果")
                            ForEach(searchResults) { track in
                                trackRow(track)
                            }
                        }

                        sectionHeader("播放队列 (\(player.queue.count))")
                        ForEach(player.queue) { track in
                            trackRow(track)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 110)
                }

                if player.currentTrack != nil {
                    MiniPlayerView(themeColor: themeColor) {
                        showPlayer = true
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                }
            }
            .navigationTitle("CodaLite")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showImport = true
                    } label: {
                        Image(systemName: "square.and.arrow.down")
                    }

                    Button {
                        showSources = true
                    } label: {
                        Image(systemName: "antenna.radiowaves.left.and.right")
                    }
                }
            }
            .sheet(isPresented: $showPlayer) {
                FullPlayerView(themeColor: themeColor)
            }
            .sheet(isPresented: $showImport) {
                ImportJSONSheet()
            }
            .sheet(isPresented: $showSources) {
                SourcesSheet()
            }
            .alert(
                "提示",
                isPresented: Binding(
                    get: { player.statusMessage != nil },
                    set: { if !$0 { player.statusMessage = nil } }
                )
            ) {
                Button("好", role: .cancel) {}
            } message: {
                Text(player.statusMessage ?? "")
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("搜索已启用音源...", text: $query)
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
                .onSubmit {
                    Task { await runSearch() }
                }
            if !query.isEmpty {
                Button {
                    query = ""
                    searchResults = []
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(.white.opacity(0.9))
    }

    private func trackRow(_ track: Track) -> some View {
        let isCurrent = player.currentTrack?.id == track.id
        return Button {
            player.playTrack(track)
        } label: {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 48, height: 48)
                    .overlay {
                        Image(systemName: isCurrent && player.isPlaying ? "waveform" : "music.note")
                            .foregroundStyle(isCurrent ? .white : .white.opacity(0.75))
                    }

                VStack(alignment: .leading, spacing: 3) {
                    Text(track.title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(track.artist) · \(track.sourceName)")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.68))
                        .lineLimit(1)
                }

                Spacer()

                if isCurrent {
                    Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.white)
                }
            }
            .padding(10)
            .background(
                Color.white.opacity(isCurrent ? 0.16 : 0.06),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    private func runSearch() async {
        isSearching = true
        searchResults = await player.search(query: query)
        isSearching = false
    }
}
