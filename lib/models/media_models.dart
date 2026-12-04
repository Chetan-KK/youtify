class Video {
  const Video({
    required this.id,
    required this.title,
    required this.artist,
    this.views = 'YouTube Music',
    this.duration = '',
    this.audioUrl,
    this.artworkUrl,
  });

  final String id;
  final String title;
  final String artist;
  final String views;
  final String duration;
  final String? audioUrl;
  final String? artworkUrl;

  bool get hasBackgroundAudio => audioUrl != null && audioUrl!.isNotEmpty;

  String get resolvedArtworkUrl =>
      artworkUrl ?? 'https://i.ytimg.com/vi/$id/mqdefault.jpg';

  factory Video.fromJson(Map<String, dynamic> json) => Video(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? '',
    artist: json['artist'] as String? ?? 'YouTube Music',
    views: json['views'] as String? ?? 'YouTube Music',
    duration: json['duration'] as String? ?? '',
    audioUrl: json['audioUrl'] as String?,
    artworkUrl: json['artworkUrl'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'artist': artist,
    'views': views,
    'duration': duration,
    if (audioUrl != null) 'audioUrl': audioUrl,
    if (artworkUrl != null) 'artworkUrl': artworkUrl,
  };
}

class MusicAlbum {
  const MusicAlbum({
    required this.playlistId,
    required this.title,
    required this.artist,
    required this.coverVideoId,
    this.coverUrl,
  });

  final String playlistId;
  final String title;
  final String artist;
  final String coverVideoId;
  final String? coverUrl;

  factory MusicAlbum.fromJson(Map<String, dynamic> json) => MusicAlbum(
    playlistId: json['playlistId'] as String? ?? '',
    title: json['title'] as String? ?? 'Playlist',
    artist: json['artist'] as String? ?? 'YouTube Music',
    coverVideoId: json['coverVideoId'] as String? ?? '',
    coverUrl: json['coverUrl'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'playlistId': playlistId,
    'title': title,
    'artist': artist,
    'coverVideoId': coverVideoId,
    if (coverUrl != null) 'coverUrl': coverUrl,
  };
}
