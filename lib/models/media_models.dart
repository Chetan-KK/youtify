class Video {
  const Video({
    required this.id,
    required this.title,
    required this.artist,
    this.views = 'YouTube Music',
    this.duration = '',
    this.audioUrl,
    this.artworkUrl,
    this.addedById,
    this.addedByName,
  });

  final String id;
  final String title;
  final String artist;
  final String views;
  final String duration;
  final String? audioUrl;
  final String? artworkUrl;
  final String? addedById;
  final String? addedByName;

  bool get hasBackgroundAudio => audioUrl != null && audioUrl!.isNotEmpty;

  String get resolvedArtworkUrl =>
      artworkUrl ?? 'https://i.ytimg.com/vi/$id/mqdefault.jpg';

  String get resolvedLowArtworkUrl => resolveLowArtworkUrl(resolvedArtworkUrl);

  String get resolvedHdArtworkUrl => resolveHdArtworkUrl(resolvedArtworkUrl);

  factory Video.fromJson(Map<String, dynamic> json) => Video(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? '',
    artist: json['artist'] as String? ?? 'YouTube Music',
    views: json['views'] as String? ?? 'YouTube Music',
    duration: json['duration'] as String? ?? '',
    audioUrl: json['audioUrl'] as String?,
    artworkUrl: json['artworkUrl'] as String?,
    addedById: json['addedById'] as String?,
    addedByName: json['addedByName'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'artist': artist,
    'views': views,
    'duration': duration,
    if (audioUrl != null) 'audioUrl': audioUrl,
    if (artworkUrl != null) 'artworkUrl': artworkUrl,
    if (addedById != null) 'addedById': addedById,
    if (addedByName != null) 'addedByName': addedByName,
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

class PublicPlaylistResult {
  const PublicPlaylistResult({
    required this.id,
    required this.name,
    required this.ownerName,
    required this.coverVideoId,
    this.coverUrl,
    this.trackCount = 0,
    this.tracks = const [],
  });

  final String id;
  final String name;
  final String ownerName;
  final String coverVideoId;
  final String? coverUrl;
  final int trackCount;
  final List<Video> tracks;

  factory PublicPlaylistResult.fromJson(Map<String, dynamic> json) {
    final parsedTracks = (json['tracks'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(Video.fromJson)
        .where((v) => v.id.isNotEmpty)
        .toList();
    return PublicPlaylistResult(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Playlist',
      ownerName: json['ownerName'] as String? ?? 'Youtify User',
      coverVideoId:
          (json['coverVideoId'] as String? ?? '').isNotEmpty
              ? json['coverVideoId'] as String
              : (parsedTracks.isNotEmpty ? parsedTracks.first.id : ''),
      coverUrl: json['coverUrl'] as String?,
      trackCount: (json['trackCount'] as num?)?.toInt() ?? parsedTracks.length,
      tracks: parsedTracks,
    );
  }
}

String resolveLowArtworkUrl(String url) {
  if (url.contains('i.ytimg.com/vi/')) {
    return url
        .replaceAll('/maxresdefault.jpg', '/mqdefault.jpg')
        .replaceAll('/sddefault.jpg', '/mqdefault.jpg')
        .replaceAll('/hqdefault.jpg', '/mqdefault.jpg')
        .replaceAll('/default.jpg', '/mqdefault.jpg');
  }
  return url;
}

String resolveHdArtworkUrl(String url) {
  if (url.contains('i.ytimg.com/vi/')) {
    return url
        .replaceAll('/mqdefault.jpg', '/maxresdefault.jpg')
        .replaceAll('/hqdefault.jpg', '/maxresdefault.jpg')
        .replaceAll('/sddefault.jpg', '/maxresdefault.jpg')
        .replaceAll('/default.jpg', '/maxresdefault.jpg');
  }
  if (url.contains('googleusercontent.com') || url.contains('ggpht.com')) {
    final upgradedSize = url.replaceAllMapped(
      RegExp(r'=w\d+-h\d+'),
      (_) => '=w720-h720',
    );
    return upgradedSize.replaceAllMapped(RegExp(r'=s\d+'), (_) => '=s720');
  }
  return url;
}
