import Foundation
import AVFoundation
import MediaPlayer
import UIKit

@MainActor
final class PlayerManager: ObservableObject {
    static let shared = PlayerManager()

    @Published var queue: [Track] = []
    @Published var currentIndex: Int = 0
    @Published var isPlaying: Bool = false
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var lyrics: [LyricLine] = []
    @Published var activeLyricIndex: Int = 0
    @Published var coverImage: UIImage? = nil
    @Published var sourceConfigs: [SourceConfig] = []
    @Published var statusMessage: String? = nil

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private let aggregator = SourceAggregator()

    private let queueKey = "codalite_queue_v1"
    private let sourcesKey = "codalite_sources_v1"

    private init() {
        configureAudioSession()
        configureRemoteCommands()
        loadPersistedState()
    }

    var currentTrack: Track? {
        guard queue.indices.contains(currentIndex) else { return nil }
        return queue[currentIndex]
    }

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            statusMessage = "音频会话初始化失败"
        }
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let e = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(to: e.positionTime) }
            return .success
        }
    }

    private func loadPersistedState() {
        if let data = UserDefaults.standard.data(forKey: sourcesKey),
           let decoded = try? JSONDecoder().decode([SourceConfig].self, from: data) {
            sourceConfigs = decoded
        } else {
            sourceConfigs = [
                SourceConfig(id: "default-json", name: "Sample Feed", endpoint: "", enabled: false)
            ]
        }

        if let data = UserDefaults.standard.data(forKey: queueKey),
           let decoded = try? JSONDecoder().decode([Track].self, from: data),
           !decoded.isEmpty {
            queue = decoded
            prepareTrack(at: 0, autoPlay: false)
        } else {
            queue = [
                Track(
                    id: "demo-1",
                    title: "Night Cruise",
                    artist: "Coda Demo",
                    album: "SoundHelix",
                    duration: 372,
                    audioURL: "https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3",
                    coverURL: nil,
                    lrcText: "[00:01.00]CodaLite Background Audio Ready\n[00:06.00]Import JSON playlist or search enabled sources",
                    sourceName: "Demo"
                )
            ]
            prepareTrack(at: 0, autoPlay: false)
        }
    }

    func saveSources() {
        if let data = try? JSONEncoder().encode(sourceConfigs) {
            UserDefaults.standard.set(data, forKey: sourcesKey)
        }
    }

    func saveQueue() {
        if let data = try? JSONEncoder().encode(queue) {
            UserDefaults.standard.set(data, forKey: queueKey)
        }
    }

    func addSource(name: String, endpoint: String) {
        let item = SourceConfig(
            id: UUID().uuidString,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Custom Feed" : name,
            endpoint: endpoint.trimmingCharacters(in: .whitespacesAndNewlines),
            enabled: true
        )
        sourceConfigs.append(item)
        saveSources()
    }

    func toggleSource(_ id: String) {
        guard let idx = sourceConfigs.firstIndex(where: { $0.id == id }) else { return }
        sourceConfigs[idx].enabled.toggle()
        saveSources()
    }

    func removeSource(at offsets: IndexSet) {
        sourceConfigs.remove(atOffsets: offsets)
        saveSources()
    }

    func search(query: String) async -> [Track] {
        await aggregator.searchAll(query: query, configs: sourceConfigs)
    }

    func importJSON(text: String) {
        guard let data = text.data(using: .utf8) else {
            statusMessage = "JSON 编码无效"
            return
        }
        let decoder = JSONDecoder()
        var imported: [Track] = []

        if let list = try? decoder.decode([TrackImport].self, from: data) {
            imported = list.enumerated().map { idx, item in
                Track(
                    id: "import-\(UUID().uuidString)-\(idx)",
                    title: item.title,
                    artist: item.artist ?? "Unknown Artist",
                    album: item.album ?? "Imported",
                    duration: item.duration ?? 0,
                    audioURL: item.audioURL,
                    coverURL: item.coverURL,
                    lrcText: item.lrcText,
                    sourceName: item.sourceName ?? "JSON"
                )
            }
        } else if let playlist = try? decoder.decode(PlaylistImport.self, from: data) {
            imported = playlist.tracks.enumerated().map { idx, item in
                Track(
                    id: "import-\(UUID().uuidString)-\(idx)",
                    title: item.title,
                    artist: item.artist ?? "Unknown Artist",
                    album: item.album ?? (playlist.name ?? "Imported"),
                    duration: item.duration ?? 0,
                    audioURL: item.audioURL,
                    coverURL: item.coverURL,
                    lrcText: item.lrcText,
                    sourceName: item.sourceName ?? (playlist.name ?? "JSON")
                )
            }
        }

        guard !imported.isEmpty else {
            statusMessage = "未解析到有效曲目"
            return
        }

        queue = imported
        saveQueue()
        prepareTrack(at: 0, autoPlay: true)
        statusMessage = "已导入 \(imported.count) 首曲目"
    }

    func playTrack(_ track: Track) {
        if let idx = queue.firstIndex(where: { $0.id == track.id }) {
            prepareTrack(at: idx, autoPlay: true)
        } else {
            queue.insert(track, at: 0)
            saveQueue()
            prepareTrack(at: 0, autoPlay: true)
        }
    }

    func togglePlayPause() {
        isPlaying ? pause() : resume()
    }

    func resume() {
        configureAudioSession()
        player?.play()
        isPlaying = true
        updateNowPlayingInfo()
    }

    func pause() {
        player?.pause()
        isPlaying = false
        updateNowPlayingInfo()
    }

    func next() {
        guard !queue.isEmpty else { return }
        let nextIdx = (currentIndex + 1) % queue.count
        prepareTrack(at: nextIdx, autoPlay: true)
    }

    func previous() {
        guard !queue.isEmpty else { return }
        let prevIdx = (currentIndex - 1 + queue.count) % queue.count
        prepareTrack(at: prevIdx, autoPlay: true)
    }

    func seek(to time: TimeInterval) {
        let clamped = max(0, min(time, duration > 0 ? duration : time))
        let cmTime = CMTime(seconds: clamped, preferredTimescale: 600)
        player?.seek(to: cmTime)
        currentTime = clamped
        updateActiveLyric()
        updateNowPlayingInfo()
    }

    private func prepareTrack(at index: Int, autoPlay: Bool) {
        guard queue.indices.contains(index) else { return }
        currentIndex = index
        let track = queue[index]

        lyrics = LRCParser.parse(track.lrcText)
        activeLyricIndex = 0
        currentTime = 0
        duration = track.duration
        coverImage = nil

        cleanupObservers()

        guard let url = URL(string: track.audioURL) else {
            statusMessage = "音频链接无效"
            return
        }

        let item = AVPlayerItem(url: url)
        let newPlayer = AVPlayer(playerItem: item)
        newPlayer.automaticallyWaitsToMinimizeStalling = true
        player = newPlayer

        timeObserver = newPlayer.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }
                let sec = time.seconds
                if sec.isFinite {
                    self.currentTime = sec
                    if let d = self.player?.currentItem?.duration.seconds, d.isFinite, d > 0 {
                        self.duration = d
                    }
                    self.updateActiveLyric()
                }
            }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.next()
            }
        }

        loadCover(from: track.coverURL)

        if autoPlay {
            resume()
        } else {
            isPlaying = false
            updateNowPlayingInfo()
        }
    }

    private func cleanupObservers() {
        if let timeObserver, let player {
            player.removeTimeObserver(timeObserver)
        }
        timeObserver = nil
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        endObserver = nil
    }

    private func updateActiveLyric() {
        guard !lyrics.isEmpty else {
            activeLyricIndex = 0
            return
        }
        var idx = 0
        for (i, line) in lyrics.enumerated() {
            if currentTime >= line.time {
                idx = i
            } else {
                break
            }
        }
        activeLyricIndex = idx
    }

    private func loadCover(from urlString: String?) {
        guard let urlString, let url = URL(string: urlString) else { return }
        Task {
            if let (data, _) = try? await URLSession.shared.data(from: url),
               let img = UIImage(data: data) {
                self.coverImage = img
                self.updateNowPlayingInfo()
            }
        }
    }

    private func updateNowPlayingInfo() {
        guard let track = currentTrack else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPMediaItemPropertyPlaybackDuration: duration > 0 ? duration : track.duration,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if let coverImage {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: coverImage.size) { _ in coverImage }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
