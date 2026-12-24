import Foundation

protocol MusicSourcePlugin {
    var name: String { get }
    func search(query: String, config: SourceConfig) async throws -> [Track]
}

struct JSONEndpointPlugin: MusicSourcePlugin {
    let name = "JSON Feed"

    func search(query: String, config: SourceConfig) async throws -> [Track] {
        guard config.enabled,
              var components = URLComponents(string: config.endpoint) else {
            return []
        }

        var items = components.queryItems ?? []
        items.append(URLQueryItem(name: "q", value: query))
        components.queryItems = items

        guard let url = components.url else { return [] }

        let (data, response) = try await URLSession.shared.data(from: url)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }

        let decoder = JSONDecoder()
        if let tracks = try? decoder.decode([TrackImport].self, from: data) {
            return mapImports(tracks, fallbackSource: config.name)
        }

        let playlist = try decoder.decode(PlaylistImport.self, from: data)
        return mapImports(playlist.tracks, fallbackSource: playlist.name ?? config.name)
    }

    private func mapImports(_ imports: [TrackImport], fallbackSource: String) -> [Track] {
        imports.enumerated().map { idx, item in
            Track(
                id: "\(fallbackSource)-\(idx)-\(item.title)",
                title: item.title,
                artist: item.artist ?? "Unknown Artist",
                album: item.album ?? "Single",
                duration: item.duration ?? 0,
                audioURL: item.audioURL,
                coverURL: item.coverURL,
                lrcText: item.lrcText,
                sourceName: item.sourceName ?? fallbackSource
            )
        }
    }
}

actor SourceAggregator {
    private let plugins: [MusicSourcePlugin] = [JSONEndpointPlugin()]

    func searchAll(query: String, configs: [SourceConfig]) async -> [Track] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let activeConfigs = configs.filter { $0.enabled && !$0.endpoint.isEmpty }
        guard !activeConfigs.isEmpty else { return [] }

        var results: [Track] = []
        await withTaskGroup(of: [Track].self) { group in
            for config in activeConfigs {
                group.addTask {
                    for plugin in self.plugins {
                        if let tracks = try? await plugin.search(query: trimmed, config: config), !tracks.isEmpty {
                            return tracks
                        }
                    }
                    return []
                }
            }

            for await batch in group {
                results.append(contentsOf: batch)
            }
        }
        return results
    }
}
