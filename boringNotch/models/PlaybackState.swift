//
//  PlaybackState.swift
//  NotchFun
//
//  Created by Alexander on 2025-03-29.
//

import Foundation

enum RepeatMode: Int, Codable {
    case off = 1
    case one = 2
    case all = 3
}

struct PlaybackState {
    var bundleIdentifier: String
    var isPlaying: Bool = false
    var title: String = "I'm Handsome"
    var artist: String = "Me"
    var album: String = "Self Love"
    var currentTime: Double = 0
    var duration: Double = 0
    var playbackRate: Double = 1
    var isShuffled: Bool = false
    var repeatMode: RepeatMode = .off
    var lastUpdated: Date = Date.distantPast
    var artwork: Data?
    var volume: Double = 0.5
    var isFavorite: Bool = false
    /// What the app accepts; nil when unknown, which shows every control.
    var commands: PlaybackCommands? = nil
}

extension PlaybackState: Equatable {
    static func == (lhs: PlaybackState, rhs: PlaybackState) -> Bool {
        return lhs.bundleIdentifier == rhs.bundleIdentifier
            && lhs.isPlaying == rhs.isPlaying
            && lhs.title == rhs.title
            && lhs.artist == rhs.artist
            && lhs.album == rhs.album
            && lhs.currentTime == rhs.currentTime
            && lhs.duration == rhs.duration
            && lhs.isShuffled == rhs.isShuffled
            && lhs.repeatMode == rhs.repeatMode
            && lhs.artwork == rhs.artwork
            && lhs.isFavorite == rhs.isFavorite
            && lhs.commands == rhs.commands
    }
}

/// What the playing app says it accepts, from MediaRemote's supported-commands list
/// (mediaremote-adapter 0.9.0 and later). Lets the music controls grey out what would
/// do nothing: a web player usually takes only play, pause and seek, yet Previous,
/// Next, Shuffle and Repeat used to show for it and silently fail.
struct PlaybackCommands: Equatable, Sendable {
    struct Command: Decodable, Equatable, Sendable {
        let id: Int
        let name: String?
        let enabled: Bool?
    }

    enum Action: Sendable {
        case previous, next, shuffle, repeatMode, seek
    }

    enum Availability: Equatable, Sendable {
        /// Supported and enabled right now.
        case available
        /// Supported, but switched off for the moment, as Next is at the end of a queue.
        case disabled
        /// The app doesn't offer it at all.
        case unsupported

        var isAvailable: Bool { self == .available }
    }

    let commands: [Command]

    /// nil when the list says nothing trustworthy. Every real player takes play, pause or
    /// play/pause, so a list without one of them is treated as unknown rather than as
    /// "supports nothing", which would grey out every control.
    init?(_ commands: [Command]) {
        guard commands.contains(where: { [0, 1, 2].contains($0.id) }) else { return nil }
        self.commands = commands
    }

    func availability(_ action: Action) -> Availability {
        let matching = commands.filter { Self.matches($0, action) }
        guard !matching.isEmpty else { return .unsupported }
        return matching.contains { $0.enabled ?? true } ? .available : .disabled
    }

    /// MediaRemote's command ids, with the names as a fallback should an id ever move.
    /// Shuffle and repeat each have two commands: the "advance" toggle and the "change"
    /// command NotchFun sends through MRMediaRemoteSetShuffleMode/SetRepeatMode.
    private static func matches(_ command: Command, _ action: Action) -> Bool {
        let name = command.name ?? ""
        switch action {
        case .previous: return command.id == 5 || name == "PreviousTrack"
        case .next: return command.id == 4 || name == "NextTrack"
        case .shuffle: return [6, 26].contains(command.id) || name.hasSuffix("ShuffleMode")
        case .repeatMode: return [7, 25].contains(command.id) || name.hasSuffix("RepeatMode")
        case .seek: return command.id == 24 || name == "SeekToPlaybackPosition"
        }
    }
}
