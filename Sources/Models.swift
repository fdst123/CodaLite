import Foundation

struct Track: Identifiable, Codable, Equatable {
    let id: String
    let title: String
    let artist: String
    let album: String
    let duration: TimeInterval
    let audioURL: String
    let coverURL: String?
    let lrcText: String?
    let sourceName: String
}

struct LyricLine: Identifiable, Equatable {
    let id = UUID()
    let time: TimeInterval
    let text: String
}

struct SourceConfig: Identifiable, Codable, Equatable {
    let id: String
    var name: String
    var endpoint: String
    var enabled: Bool
}

struct TrackImport: Codable {
    let title: String
    let artist: String?
    let album: String?
    let duration: TimeInterval?
    let audioURL: String
    let coverURL: String?
    let lrcText: String?
    let sourceName: String?
}

struct PlaylistImport: Codable {
    let name: String?
    let tracks: [TrackImport]
}
