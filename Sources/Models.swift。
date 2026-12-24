import Foundation

struct Track: Identifiable, Codable, Equatable {
    let id: String
    var title: String
    var artist: String
    var album: String
    var duration: TimeInterval
    var audioURL: String
    var coverURL: String?
    var lrcText: String?
    var sourceName: String
}

struct PlaylistImport: Codable {
    var name: String?
    var tracks: [TrackImport]
}

struct TrackImport: Codable {
    var title: String
    var artist: String?
    var album: String?
    var duration: TimeInterval?
    var audioURL: String
    var coverURL: String?
    var lrcText: String?
    var sourceName: String?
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
