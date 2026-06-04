import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:rxdart/rxdart.dart';
import 'package:spotify_app/main.dart';
import 'package:spotify_app/presentation/root/pages/home.dart';

// ---------------------------------------------------------------------------
// Combined stream model — avoids nested StreamBuilders rebuilding on every tick
// ---------------------------------------------------------------------------
class _PlayerState {
  final MediaItem? mediaItem;
  final PlaybackState playbackState;

  const _PlayerState({required this.mediaItem, required this.playbackState});

  Duration get duration => mediaItem?.duration ?? Duration.zero;
  Duration get position => playbackState.position;
  bool get isPlaying => playbackState.playing;
}

// ---------------------------------------------------------------------------
// SongPlayerPage
// ---------------------------------------------------------------------------
class SongPlayerPage extends StatefulWidget {
  final SongModel song;
  const SongPlayerPage({super.key, required this.song});

  @override
  State<SongPlayerPage> createState() => _SongPlayerPageState();
}

class _SongPlayerPageState extends State<SongPlayerPage> {
  bool _isFavorite = false;

  // Combined stream so the slider and controls share one subscription
  late final Stream<_PlayerState> _playerStream = Rx.combineLatest2(
    audioHandler.mediaItem,
    audioHandler.playbackState,
    (MediaItem? item, PlaybackState state) =>
        _PlayerState(mediaItem: item, playbackState: state),
  );

  @override
  void initState() {
    super.initState();
    _setupPlayer();
  }

  // FIX 1: Only start playback when the song actually changes
  void _setupPlayer() {
    final current = audioHandler.mediaItem.value;
    final isSameSong = current?.id == widget.song.songUrl;
    if (!isSameSong) {
      audioHandler.playSong(
        widget.song.songUrl,
        widget.song.title,
        widget.song.artist,
        widget.song.coverUrl,
      );
    }
  }

  void _toggleFavorite() {
    setState(() => _isFavorite = !_isFavorite);
    // TODO: persist to your favourites repository here
  }

  String _formatDuration(Duration duration) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(duration.inMinutes.remainder(60))}:${two(duration.inSeconds.remainder(60))}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.keyboard_arrow_down, size: 30),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Now playing', style: TextStyle(fontSize: 18)),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: () {
              // TODO: show bottom sheet with song options
            },
            icon: const Icon(Icons.more_vert),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          children: [
            const SizedBox(height: 20),

            // ----------------------------------------------------------------
            // Cover Art — FIX 5: proper loading + error states
            // ----------------------------------------------------------------
            ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: SizedBox(
                height: 350,
                width: double.infinity,
                child: Image.network(
                  widget.song.coverUrl,
                  fit: BoxFit.cover,
                  loadingBuilder: (_, child, progress) {
                    if (progress == null) return child;
                    return Container(
                      color: Colors.grey[200],
                      child: const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    );
                  },
                  errorBuilder: (_, __, ___) => Container(
                    color: Colors.grey[200],
                    child: const Icon(
                      Icons.music_note,
                      size: 80,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 30),

            // ----------------------------------------------------------------
            // Title, artist, and favourite
            // ----------------------------------------------------------------
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.song.title,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.song.artist,
                        style: const TextStyle(
                          fontSize: 18,
                          color: Colors.grey,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                // FIX 2a: favourite button is now stateful
                IconButton(
                  onPressed: _toggleFavorite,
                  icon: Icon(
                    _isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: _isFavorite ? const Color(0xFF1DB954) : null,
                    size: 30,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 30),

            // ----------------------------------------------------------------
            // Slider + time labels
            // FIX 3 & 4: single StreamBuilder, guarded slider max
            // ----------------------------------------------------------------
            StreamBuilder<_PlayerState>(
              stream: _playerStream,
              builder: (context, snapshot) {
                final state = snapshot.data;
                final duration = state?.duration ?? Duration.zero;
                final position = state?.position ?? Duration.zero;

                // FIX 4: clamp max to at least 1 so Slider never gets max==0
                final maxSecs =
                    duration.inSeconds.toDouble().clamp(1.0, double.infinity);
                final valSecs =
                    position.inSeconds.toDouble().clamp(0.0, maxSecs);

                return Column(
                  children: [
                    Slider(
                      activeColor: Colors.grey[700],
                      inactiveColor: Colors.grey[300],
                      value: valSecs,
                      max: maxSecs,
                      // Disable the slider while we have no real duration yet
                      onChanged: duration > Duration.zero
                          ? (value) => audioHandler
                              .seek(Duration(seconds: value.toInt()))
                          : null,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_formatDuration(position)),
                        Text(_formatDuration(duration)),
                      ],
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 20),

            // ----------------------------------------------------------------
            // Playback controls
            // FIX 2b: skip buttons are now wired up
            // FIX 6: extracted into its own widget (_PlayerControls)
            // ----------------------------------------------------------------
            const _PlayerControls(),

            const Spacer(),
            const Icon(Icons.keyboard_arrow_up),
            const Text('Lyrics'),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// FIX 6: Extracted controls widget — only rebuilds when playback state changes
// ---------------------------------------------------------------------------
class _PlayerControls extends StatelessWidget {
  const _PlayerControls();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<PlaybackState>(
      stream: audioHandler.playbackState,
      builder: (context, snapshot) {
        final isPlaying = snapshot.data?.playing ?? false;

        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              icon: Icon(Icons.repeat, color: Colors.grey[600]),
              onPressed: () {
                // TODO: cycle through repeat modes
              },
            ),

            // FIX 2b: skip previous
            IconButton(
              icon: const Icon(Icons.skip_previous, size: 40),
              onPressed: () => audioHandler.skipToPrevious(),
            ),

            // Play / pause
            GestureDetector(
              onTap: () {
                if (isPlaying) {
                  audioHandler.pause();
                } else {
                  audioHandler.play();
                }
              },
              child: Container(
                height: 80,
                width: 80,
                decoration: const BoxDecoration(
                  color: Color(0xFF1DB954),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isPlaying ? Icons.pause : Icons.play_arrow,
                  color: Colors.white,
                  size: 40,
                ),
              ),
            ),

            // FIX 2b: skip next
            IconButton(
              icon: const Icon(Icons.skip_next, size: 40),
              onPressed: () => audioHandler.skipToNext(),
            ),

            IconButton(
              icon: Icon(Icons.shuffle, color: Colors.grey[600]),
              onPressed: () {
                // TODO: toggle shuffle mode
              },
            ),
          ],
        );
      },
    );
  }
}