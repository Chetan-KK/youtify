import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  runApp(const YoutifyApp());
}

class Video {
  const Video({required this.id, required this.title, required this.artist, required this.views, required this.art, required this.duration});
  final String id, title, artist, views, art, duration;
}

const demoVideos = [
  Video(id: 'kJQP7kiw5Fk', title: 'Despacito', artist: 'Luis Fonsi ft. Daddy Yankee', views: '8.6B views', art: 'from-blue', duration: '4:42'),
  Video(id: 'JGwWNGJdvx8', title: 'Shape of You', artist: 'Ed Sheeran', views: '6.3B views', art: 'from-coral', duration: '4:24'),
  Video(id: 'RgKAFK5djSk', title: 'See You Again', artist: 'Wiz Khalifa ft. Charlie Puth', views: '6.2B views', art: 'from-violet', duration: '3:58'),
  Video(id: 'CevxZvSJLk8', title: 'Roar', artist: 'Katy Perry', views: '4.1B views', art: 'from-gold', duration: '4:30'),
  Video(id: 'YQHsXMglC9A', title: 'Hello', artist: 'Adele', views: '3.2B views', art: 'from-mint', duration: '6:07'),
  Video(id: 'OPf0YbXqDm0', title: 'Uptown Funk', artist: 'Mark Ronson ft. Bruno Mars', views: '5.1B views', art: 'from-orange', duration: '4:31'),
];

class YoutifyApp extends StatelessWidget {
  const YoutifyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Youtify',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(useMaterial3: true, brightness: Brightness.dark, scaffoldBackgroundColor: const Color(0xff0b0b0d), colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xffff3548), brightness: Brightness.dark)),
        home: const HomePage(),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final search = TextEditingController();
  String category = 'For you';
  String query = '';
  List<Video> videos = demoVideos;
  bool loading = false;
  String? error;

  Future<void> findVideos(String value) async {
    setState(() { query = value; error = null; });
    final key = dotenv.env['YOUTUBE_API_KEY'] ?? '';
    if (value.trim().isEmpty || key.isEmpty || key == 'YOUR_YOUTUBE_API_KEY') {
      setState(() => videos = demoVideos);
      return;
    }
    setState(() => loading = true);
    try {
      final uri = Uri.https('www.googleapis.com', '/youtube/v3/search', {'part': 'snippet', 'type': 'video', 'videoCategoryId': '10', 'videoEmbeddable': 'true', 'maxResults': '18', 'q': value, 'key': key});
      final response = await http.get(uri);
      if (response.statusCode != 200) throw Exception('YouTube search is unavailable. Check your API key and quota.');
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final results = (data['items'] as List).map((item) {
        final snippet = item['snippet'];
        return Video(id: item['id']['videoId'], title: snippet['title'], artist: snippet['channelTitle'], views: 'YouTube music', art: 'from-blue', duration: '');
      }).toList();
      if (mounted) setState(() => videos = results);
    } catch (e) {
      if (mounted) setState(() { error = e.toString().replaceFirst('Exception: ', ''); videos = demoVideos; });
    } finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 900;
    final apiKey = dotenv.env['YOUTUBE_API_KEY'] ?? '';
    final hasRealKey = apiKey.isNotEmpty && apiKey != 'YOUR_YOUTUBE_API_KEY';
    final filtered = videos.where((v) => hasRealKey || query.isEmpty || '${v.title} ${v.artist}'.toLowerCase().contains(query.toLowerCase())).toList();
    return Scaffold(
      body: SafeArea(child: Row(children: [
        if (wide) _Sidebar(onHome: () => setState(() { category = 'For you'; query = ''; search.clear(); videos = demoVideos; })),
        Expanded(child: CustomScrollView(slivers: [
          SliverToBoxAdapter(child: _Header(search: search, onSearch: findVideos, wide: wide)),
          SliverToBoxAdapter(child: _Intro(category: category, onCategory: (c) => setState(() => category = c))),
          if (loading) const SliverToBoxAdapter(child: LinearProgressIndicator(minHeight: 2, color: Color(0xffff3548))),
          if (error != null) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 28), child: Text(error!, style: const TextStyle(color: Color(0xffff9b9b))))),
          SliverPadding(padding: const EdgeInsets.fromLTRB(28, 12, 28, 32), sliver: SliverGrid.builder(
            itemCount: filtered.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: wide ? 3 : MediaQuery.sizeOf(context).width > 600 ? 2 : 1, crossAxisSpacing: 22, mainAxisSpacing: 26, childAspectRatio: MediaQuery.sizeOf(context).width < 600 ? 1.55 : 1.18),
            itemBuilder: (context, index) => _VideoCard(video: filtered[index], index: index, onTap: () => _play(filtered[index])),
          )),
        ])),
      ])),
      bottomNavigationBar: wide ? null : NavigationBar(backgroundColor: const Color(0xff111114), indicatorColor: const Color(0xff392126), selectedIndex: 0, destinations: const [NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'), NavigationDestination(icon: Icon(Icons.explore_outlined), label: 'Explore'), NavigationDestination(icon: Icon(Icons.library_music_outlined), label: 'Library')]),
    );
  }

  void _play(Video video) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlayerPage(video: video)));
}

class _Header extends StatelessWidget {
  const _Header({required this.search, required this.onSearch, required this.wide});
  final TextEditingController search;
  final ValueChanged<String> onSearch;
  final bool wide;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(28, 16, 28, 8), child: Row(children: [
    if (!wide) const Icon(Icons.graphic_eq_rounded, color: Color(0xffff3548), size: 30),
    if (!wide) const SizedBox(width: 9),
    if (!wide) const Text('youtify', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -1)),
    if (!wide) const SizedBox(width: 24),
    Expanded(child: Container(height: 46, constraints: const BoxConstraints(maxWidth: 560), decoration: BoxDecoration(color: const Color(0xff18181c), borderRadius: BorderRadius.circular(30), border: Border.all(color: const Color(0xff29292e))), child: TextField(controller: search, onSubmitted: onSearch, style: const TextStyle(fontSize: 14), decoration: InputDecoration(hintText: 'Search songs, artists, albums...', hintStyle: const TextStyle(color: Color(0xff77777f)), prefixIcon: const Icon(Icons.search, size: 20, color: Color(0xffaaaab1)), suffixIcon: IconButton(onPressed: () => onSearch(search.text), icon: const Icon(Icons.arrow_forward, size: 18)), border: InputBorder.none, contentPadding: const EdgeInsets.symmetric(vertical: 12))))),
    const SizedBox(width: 18), const CircleAvatar(radius: 19, backgroundColor: Color(0xff30252a), child: Icon(Icons.person_outline, size: 20, color: Color(0xffffa0aa))),
  ]));
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.onHome}); final VoidCallback onHome;
  @override
  Widget build(BuildContext context) => Container(width: 220, padding: const EdgeInsets.all(22), decoration: const BoxDecoration(border: Border(right: BorderSide(color: Color(0xff222226)))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Row(children: [Icon(Icons.graphic_eq, color: Color(0xffff3548), size: 30), SizedBox(width: 9), Text('youtify', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -1))]), const SizedBox(height: 46), _sideItem(Icons.home_rounded, 'Home', true, onHome), _sideItem(Icons.explore_outlined, 'Explore', false, onHome), _sideItem(Icons.library_music_outlined, 'Your library', false, onHome), const Spacer(), const Text('MADE FOR MUSIC', style: TextStyle(color: Color(0xff66666e), fontSize: 10, letterSpacing: 1.4, fontWeight: FontWeight.w700)), const SizedBox(height: 12), const Text('A little more rhythm\nin your day.', style: TextStyle(color: Color(0xff77777f), height: 1.5, fontSize: 12)), const SizedBox(height: 20)]));
  Widget _sideItem(IconData icon, String label, bool active, VoidCallback action) => Padding(padding: const EdgeInsets.only(bottom: 8), child: ListTile(onTap: action, dense: true, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), tileColor: active ? const Color(0xff261a1d) : null, leading: Icon(icon, color: active ? const Color(0xffff5262) : const Color(0xff929299), size: 21), title: Text(label, style: TextStyle(color: active ? Colors.white : const Color(0xffa2a2a8), fontWeight: active ? FontWeight.w700 : FontWeight.w500, fontSize: 13))));
}

class _Intro extends StatelessWidget {
  const _Intro({required this.category, required this.onCategory}); final String category; final ValueChanged<String> onCategory;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(28, 30, 28, 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Container(width: 4, height: 31, decoration: BoxDecoration(color: const Color(0xffff3548), borderRadius: BorderRadius.circular(4))), const SizedBox(width: 13), const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Your daily soundtrack', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -.8)), Text('Music videos picked for your mood.', style: TextStyle(color: Color(0xff85858c), fontSize: 13))])]), const SizedBox(height: 24), Wrap(spacing: 9, children: ['For you', 'Trending', 'Pop', 'Chill', 'New releases'].map((label) => ChoiceChip(label: Text(label), selected: category == label, onSelected: (_) => onCategory(label), backgroundColor: const Color(0xff17171a), selectedColor: const Color(0xffe93547), side: BorderSide(color: category == label ? const Color(0xffe93547) : const Color(0xff2a2a2e)), labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: category == label ? Colors.white : const Color(0xffb7b7bc)))).toList())]));
}

class _VideoCard extends StatelessWidget {
  const _VideoCard({required this.video, required this.index, required this.onTap}); final Video video; final int index; final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(onTap: onTap, borderRadius: BorderRadius.circular(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Stack(fit: StackFit.expand, children: [ClipRRect(borderRadius: BorderRadius.circular(15), child: Image.network('https://i.ytimg.com/vi/${video.id}/hqdefault.jpg', fit: BoxFit.cover, errorBuilder: (_, __, ___) => _art())), DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withOpacity(.04), Colors.black.withOpacity(.48)]))), Positioned(left: 12, top: 12, child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: Colors.black.withOpacity(.55), borderRadius: BorderRadius.circular(20)), child: Text(index == 0 ? '✦  FEATURED' : '♫  MUSIC VIDEO', style: const TextStyle(fontSize: 9, letterSpacing: .8, fontWeight: FontWeight.w800)))), Positioned(right: 12, bottom: 12, child: Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4), decoration: BoxDecoration(color: Colors.black.withOpacity(.72), borderRadius: BorderRadius.circular(5)), child: Text(video.duration.isEmpty ? '▶' : video.duration, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)))), const Center(child: CircleAvatar(radius: 24, backgroundColor: Color(0x8c000000), child: Icon(Icons.play_arrow_rounded, size: 33, color: Colors.white)))])), const SizedBox(height: 11), Row(crossAxisAlignment: CrossAxisAlignment.start, children: [CircleAvatar(radius: 17, backgroundColor: const Color(0xff29252a), child: Text(video.artist.substring(0, 1).toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xffff9aa4)))), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(video.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)), const SizedBox(height: 4), Text(video.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xff8b8b92))), const SizedBox(height: 2), Text(video.views, style: const TextStyle(fontSize: 10, color: Color(0xff6e6e75)))])), const Icon(Icons.more_vert, size: 19, color: Color(0xff929299))]) ]));
  Widget _art() => Container(decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xff19384a), Color(0xff70414a)])), child: const Center(child: Icon(Icons.music_note_rounded, size: 56, color: Colors.white70)));
}

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, required this.video}); final Video video;
  @override State<PlayerPage> createState() => _PlayerPageState();
}
class _PlayerPageState extends State<PlayerPage> {
  late final YoutubePlayerController controller;
  @override void initState() { super.initState(); controller = YoutubePlayerController.fromVideoId(videoId: widget.video.id, autoPlay: true, params: const YoutubePlayerParams(showControls: true, showFullscreenButton: true, playsInline: true, strictRelatedVideos: true, origin: 'https://www.youtube-nocookie.com')); }
  @override void dispose() { controller.close(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Now playing'), backgroundColor: const Color(0xff0b0b0d)), body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [StreamBuilder<YoutubePlayerValue>(stream: controller.stream, initialData: controller.value, builder: (context, snapshot) { final value = snapshot.data ?? controller.value; if (value.error.code == 152 || value.error.code == 101 || value.error.code == 150) { return Container(height: MediaQuery.sizeOf(context).width * 9 / 16, decoration: BoxDecoration(color: const Color(0xff18181c), borderRadius: BorderRadius.circular(16)), child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.open_in_new, size: 34, color: Color(0xffff5262)), const SizedBox(height: 12), const Text('This video can’t play in the app', style: TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 4), const Text('The video owner limits embedded playback.', style: TextStyle(color: Color(0xff96969d), fontSize: 12)), const SizedBox(height: 12), FilledButton.icon(onPressed: () => launchUrl(Uri.https('www.youtube.com', '/watch', {'v': widget.video.id}), mode: LaunchMode.externalApplication), icon: const Icon(Icons.play_arrow), label: const Text('Watch on YouTube'))]))); } return ClipRRect(borderRadius: BorderRadius.circular(16), child: YoutubePlayer(controller: controller, aspectRatio: 16 / 9)); }), const SizedBox(height: 20), Text(widget.video.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)), const SizedBox(height: 7), Text(widget.video.artist, style: const TextStyle(color: Color(0xffa3a3aa))), const SizedBox(height: 18), Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xff17171a), borderRadius: BorderRadius.circular(14)), child: Row(children: [const CircleAvatar(backgroundColor: Color(0xff30252a), child: Icon(Icons.graphic_eq, color: Color(0xffff5262))), const SizedBox(width: 12), Expanded(child: Text(widget.video.views, style: const TextStyle(fontWeight: FontWeight.w600))), const Icon(Icons.thumb_up_alt_outlined, size: 20), const SizedBox(width: 20), const Icon(Icons.share_outlined, size: 20)]))]));
}
