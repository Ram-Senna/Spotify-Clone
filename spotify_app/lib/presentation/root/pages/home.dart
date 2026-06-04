import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:spotify_app/common/widgets/appbar/app_bar.dart';
import 'package:spotify_app/presentation/root/pages/SongPlayerPage.dart';
import 'package:spotify_app/presentation/root/pages/local_music_page.dart';
import 'package:spotify_app/presentation/root/pages/mini_player.dart'; // ✅ import MiniPlayer

// --- 1. Data Model ---
class SongModel {
  final String artist;
  final String duration;
  final String releaseDate;
  final String title;
  final String coverUrl;
  final String songUrl;

  SongModel({
    required this.artist,
    required this.duration,
    required this.releaseDate,
    required this.title,
    required this.coverUrl,
    required this.songUrl,
  });

  factory SongModel.fromFirestore(Map<String, dynamic> data) {
    String formattedDate = '';
    if (data['releaseDate'] != null && data['releaseDate'] is Timestamp) {
      DateTime date = (data['releaseDate'] as Timestamp).toDate();
      formattedDate = "${date.day}/${date.month}/${date.year}";
    } else {
      formattedDate = data['releaseDate']?.toString() ?? '';
    }

    return SongModel(
      artist: data['artist'] ?? 'Unknown Artist',
      duration: data['duration'] ?? '0:00',
      releaseDate: formattedDate,
      title: data['title'] ?? 'No Title',
      coverUrl: data['coverUrl'] ?? '',
      songUrl: data['songUrl'] ?? '',
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedTabIndex = 0;
  int _selectedNavIndex = 0;
  final List<String> _tabs = ['News', 'Video', 'Artists', 'Podcasts'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: BasicAppbar(
        hideBack: true,
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: Icon(Icons.search, size: 28,
                  color: Theme.of(context).colorScheme.onSurface),
              onPressed: () {},
            ),
            Image.asset('assets/images/spotifylogo123.png',
                height: 40, width: 120),
            IconButton(
              icon: Icon(Icons.more_vert, size: 28,
                  color: Theme.of(context).colorScheme.onSurface),
              onPressed: () {},
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _heroBanner(),
            const SizedBox(height: 24),
            _tabBar(),
            const SizedBox(height: 16),
            _newsCardList(),
            const SizedBox(height: 24),
            _playlistSection(),
            // ✅ Extra bottom padding so last item isn't hidden behind mini player
            const SizedBox(height: 90),
          ],
        ),
      ),

      // ✅ Stack the MiniPlayer above the bottom nav bar
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(), // shows only when a song is loaded
          _bottomNav(),
        ],
      ),
    );
  }

  // --- Static Hero Banner ---
  Widget _heroBanner() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 180,
        decoration: BoxDecoration(
          color: const Color(0xFF1DB954),
          borderRadius: BorderRadius.circular(20),
        ),
        clipBehavior: Clip.hardEdge,
        child: Stack(
          children: [
            Positioned(
              right: 0, bottom: 0, top: 0,
              child: Image.asset(
                'assets/images/homeartistcard.png',
                fit: BoxFit.cover,
                width: 200,
                errorBuilder: (context, error, stackTrace) =>
                    const SizedBox(),
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('New Album',
                      style: TextStyle(color: Colors.white70, fontSize: 13)),
                  SizedBox(height: 6),
                  Text('Happier Than\nEver',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold)),
                  SizedBox(height: 6),
                  Text('Billie Eilish',
                      style: TextStyle(color: Colors.white, fontSize: 14)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: List.generate(_tabs.length, (index) {
          final isSelected = _selectedTabIndex == index;
          return GestureDetector(
            onTap: () => setState(() => _selectedTabIndex = index),
            child: Padding(
              padding: const EdgeInsets.only(right: 28),
              child: Column(
                children: [
                  Text(
                    _tabs[index],
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: isSelected
                          ? Theme.of(context).colorScheme.onSurface
                          : Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withOpacity(0.4),
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (isSelected)
                    Container(
                      height: 3,
                      width: 24,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1DB954),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  // --- Horizontal News List from Firebase ---
  Widget _newsCardList() {
    return SizedBox(
      height: 260,
      child: StreamBuilder<QuerySnapshot>(
        stream:
            FirebaseFirestore.instance.collection('Songs').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty)
            return const Center(child: Text("No songs found"));

          final songDocs = snapshot.data!.docs;
          return ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(left: 16),
            itemCount: songDocs.length,
            itemBuilder: (context, index) {
              final song = SongModel.fromFirestore(
                  songDocs[index].data() as Map<String, dynamic>);
              return GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => SongPlayerPage(song: song)),
                ),
                child: _newsCard(song),
              );
            },
          );
        },
      ),
    );
  }

  Widget _newsCard(SongModel song) {
    return Container(
      width: 200,
      margin: const EdgeInsets.only(right: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: song.coverUrl.isEmpty
                    ? Container(
                        height: 200,
                        width: 200,
                        color: Colors.grey[900],
                        child: const Icon(Icons.music_note))
                    : Image.network(
                        song.coverUrl,
                        height: 200,
                        width: 200,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            Container(
                                height: 200,
                                width: 200,
                                color: Colors.black,
                                child: const Icon(Icons.error)),
                      ),
              ),
              Positioned(
                bottom: 10,
                right: 10,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                      color: Color(0xFFE6E6E6), shape: BoxShape.circle),
                  child: const Icon(Icons.play_arrow,
                      color: Color(0xFF555555), size: 22),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(song.title,
              style: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 2),
          Text(song.artist,
              style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withOpacity(0.5))),
        ],
      ),
    );
  }

  // --- Vertical Playlist from Firebase ---
  Widget _playlistSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Playlist',
                  style: TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold)),
              Text('See More',
                  style: TextStyle(fontSize: 14, color: Colors.grey)),
            ],
          ),
          const SizedBox(height: 16),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('Songs')
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting)
                return const SizedBox();
              if (!snapshot.hasData)
                return const Text("No Playlist Data");

              final songs = snapshot.data!.docs;
              return ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: songs.length,
                itemBuilder: (context, index) {
                  final song = SongModel.fromFirestore(
                      songs[index].data() as Map<String, dynamic>);
                  return InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) =>
                              SongPlayerPage(song: song)),
                    ),
                    child: _playlistTile(song),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _playlistTile(SongModel song) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceVariant,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.play_arrow,
                size: 24,
                color: Theme.of(context).colorScheme.onSurface),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(song.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 3),
                Text(song.artist,
                    style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withOpacity(0.5))),
              ],
            ),
          ),
          Text(song.duration,
              style: const TextStyle(fontSize: 14, color: Colors.grey)),
          const SizedBox(width: 16),
          const Icon(Icons.favorite_border, color: Colors.grey, size: 22),
        ],
      ),
    );
  }

  // --- Bottom Navigation ---
  Widget _bottomNav() {
    final icons = [
      Icons.pentagon,
      Icons.library_music,
      Icons.favorite_border,
      Icons.person_outline,
    ];

    return Container(
      height: 70,
      decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(icons.length, (index) {
          final isSelected = _selectedNavIndex == index;
          return GestureDetector(
            onTap: () {
              setState(() => _selectedNavIndex = index);
              if (index == 1) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const LocalMusicPage()),
                );
              }
            },
            child: Icon(
              icons[index],
              size: 28,
              color: isSelected
                  ? const Color(0xFF1DB954)
                  : Colors.white.withOpacity(0.4),
            ),
          );
        }),
      ),
    );
  }
}