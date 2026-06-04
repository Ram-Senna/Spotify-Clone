import 'dart:io';
import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart' as aq;
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:spotify_app/main.dart';
import 'package:spotify_app/presentation/root/pages/home.dart';
import 'package:spotify_app/presentation/root/pages/SongPlayerPage.dart';
import 'package:spotify_app/presentation/root/pages/mini_player.dart'; // ✅

class LocalMusicPage extends StatefulWidget {
  const LocalMusicPage({super.key});

  @override
  State<LocalMusicPage> createState() => _LocalMusicPageState();
}

class _LocalMusicPageState extends State<LocalMusicPage> {
  final aq.OnAudioQuery _audioQuery = aq.OnAudioQuery();
  List<aq.SongModel> _songs = [];
  bool _isLoading = true;
  bool _permissionDenied = false;
  int? _currentlyPlayingIndex;
  int _selectedNavIndex = 1; // ✅ start on index 1 since this IS the local music page

  @override
  void initState() {
    super.initState();
    _requestPermissionAndLoad();
  }

  // --- Permission & Loading ---

  Future<void> _requestPermissionAndLoad() async {
    PermissionStatus status;

    if (Platform.isAndroid) {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      if (androidInfo.version.sdkInt >= 33) {
        status = await Permission.audio.request();
      } else {
        status = await Permission.storage.request();
      }
    } else {
      status = await Permission.storage.request();
    }

    if (status.isGranted) {
      await _loadSongs();
    } else {
      setState(() {
        _permissionDenied = true;
        _isLoading = false;
      });
    }
  }

  Future<void> _loadSongs() async {
    setState(() {
      _isLoading = true;
      _permissionDenied = false;
    });

    final songs = await _audioQuery.querySongs(
      sortType: aq.SongSortType.TITLE,
      orderType: aq.OrderType.ASC_OR_SMALLER,
      uriType: aq.UriType.EXTERNAL,
      ignoreCase: true,
    );

    final filtered = songs.where((s) => (s.duration ?? 0) > 30000).toList();

    setState(() {
      _songs = filtered;
      _isLoading = false;
    });
  }

  // --- Playback ---

  Future<void> _playSong(int index) async {
    final song = _songs[index];

    final String url = song.data.isNotEmpty ? song.data : (song.uri ?? '');
    if (url.isEmpty) return;

    final queue = _songs.map((s) {
      final songUrl = s.data.isNotEmpty ? s.data : (s.uri ?? '');
      return {
        'url': songUrl,
        'title': s.title,
        'artist': s.artist ?? 'Unknown Artist',
        'artUrl': '',
      };
    }).toList();

    audioHandler.setQueue(queue, index);

    final artUrl = await _getArtworkUri(song.id);

    await audioHandler.playSong(
      url,
      song.title,
      song.artist ?? 'Unknown Artist',
      artUrl,
    );

    setState(() => _currentlyPlayingIndex = index);

    if (!mounted) return;

    final playerSong = SongModel(
      title: song.title,
      artist: song.artist ?? 'Unknown Artist',
      coverUrl: artUrl,
      songUrl: url,
      duration: _formatDuration(song.duration ?? 0),
      releaseDate: '',
    );

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SongPlayerPage(song: playerSong)),
    );
  }

  Future<String> _getArtworkUri(int songId) async {
    try {
      final artwork = await _audioQuery.queryArtwork(
        songId,
        aq.ArtworkType.AUDIO,
        format: aq.ArtworkFormat.JPEG,
        size: 200,
      );
      if (artwork == null || artwork.isEmpty) return '';

      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/artwork_$songId.jpg');
      await file.writeAsBytes(artwork);
      return file.path;
    } catch (_) {
      return '';
    }
  }

  // --- Bottom Nav ---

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
        color: Theme.of(context).colorScheme.surface,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(icons.length, (index) {
          final isSelected = _selectedNavIndex == index;
          return GestureDetector(
            onTap: () {
              setState(() => _selectedNavIndex = index);
              // Index 0 = home — go back
              if (index == 0) {
                Navigator.pop(context);
              }
              // Index 1 = already here, do nothing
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

  // --- UI ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Music'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _loadSongs,
          ),
        ],
      ),
      body: _buildBody(),

      // ✅ MiniPlayer above bottom nav, same as HomePage
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          _bottomNav(),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_permissionDenied) return _permissionDeniedView();
    if (_songs.isEmpty) return _emptyView();
    return _songList();
  }

  Widget _permissionDeniedView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline, size: 64, color: Colors.grey[600]),
            const SizedBox(height: 16),
            const Text(
              'Storage permission required',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Please grant storage access to browse your local music files.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[500], fontSize: 14),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () async {
                await openAppSettings();
                await _requestPermissionAndLoad();
              },
              icon: const Icon(Icons.settings),
              label: const Text('Open Settings'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.music_off, size: 64, color: Colors.grey[600]),
          const SizedBox(height: 16),
          const Text(
            'No music found',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'No audio files longer than 30 seconds were found on this device.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey[500], fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _songList() {
    return ListView.builder(
      // ✅ bottom padding so last song isn't hidden behind mini player
      padding: const EdgeInsets.only(bottom: 90),
      itemCount: _songs.length,
      itemBuilder: (context, index) {
        final song = _songs[index];
        final isPlaying = _currentlyPlayingIndex == index;

        return ListTile(
          tileColor: isPlaying
              ? const Color(0xFF1DB954).withOpacity(0.1)
              : null,

          leading: SizedBox(
            width: 50,
            height: 50,
            child: aq.QueryArtworkWidget(
              id: song.id,
              type: aq.ArtworkType.AUDIO,
              artworkBorder: BorderRadius.circular(8),
              artworkWidth: 50,
              artworkHeight: 50,
              artworkFit: BoxFit.cover,
              nullArtworkWidget: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.grey[850],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.music_note, color: Colors.grey[500]),
              ),
            ),
          ),

          title: Text(
            song.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: isPlaying ? const Color(0xFF1DB954) : null,
            ),
          ),

          subtitle: Text(
            song.artist ?? 'Unknown Artist',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.grey[500], fontSize: 13),
          ),

          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _formatDuration(song.duration ?? 0),
                style: TextStyle(color: Colors.grey[500], fontSize: 12),
              ),
              if (isPlaying) ...[
                const SizedBox(width: 8),
                const Icon(Icons.equalizer,
                    color: Color(0xFF1DB954), size: 18),
              ],
            ],
          ),

          onTap: () => _playSong(index),
        );
      },
    );
  }

  String _formatDuration(int milliseconds) {
    final duration = Duration(milliseconds: milliseconds);
    final minutes =
        duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds =
        duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}