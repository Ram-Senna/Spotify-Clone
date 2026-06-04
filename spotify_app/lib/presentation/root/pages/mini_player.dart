import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:spotify_app/main.dart';
import 'package:spotify_app/presentation/root/pages/home.dart';
import 'package:spotify_app/presentation/root/pages/SongPlayerPage.dart';

/// A persistent mini player bar that sits above the bottom nav.
/// Drop this into any Scaffold's bottomNavigationBar slot using
/// [MiniPlayerScaffold], or add it manually above your nav bar.
///
/// It listens to [audioHandler] streams so it always reflects the
/// currently playing song — even if the user navigated away from
/// the player page.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<MediaItem?>(
      stream: audioHandler.mediaItem,
      builder: (context, mediaSnapshot) {
        final mediaItem = mediaSnapshot.data;

        // Hide the mini player when nothing is loaded yet
        if (mediaItem == null) return const SizedBox.shrink();

        return StreamBuilder<PlaybackState>(
          stream: audioHandler.playbackState,
          builder: (context, stateSnapshot) {
            final isPlaying = stateSnapshot.data?.playing ?? false;

            return GestureDetector(
              onTap: () {
                // Build a SongModel from the current MediaItem so we can
                // open SongPlayerPage without restarting playback.
                final song = SongModel(
                  title: mediaItem.title,
                  artist: mediaItem.artist ?? 'Unknown Artist',
                  coverUrl: mediaItem.artUri?.toString() ?? '',
                  songUrl: mediaItem.id,
                  duration: '',
                  releaseDate: '',
                );

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SongPlayerPage(song: song),
                  ),
                );
              },
              child: Container(
                height: 70,
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF1DB954),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    // ── Album art ──────────────────────────────────────────
                    ClipRRect(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                        bottomLeft: Radius.circular(16),
                      ),
                      child: _buildArtwork(mediaItem.artUri?.toString() ?? ''),
                    ),

                    const SizedBox(width: 12),

                    // ── Title & artist ─────────────────────────────────────
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            mediaItem.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            mediaItem.artist ?? 'Unknown Artist',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.8),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ── Controls ───────────────────────────────────────────
                    IconButton(
                      icon: const Icon(Icons.skip_previous,
                          color: Colors.white, size: 26),
                      onPressed: () => audioHandler.skipToPrevious(),
                    ),
                    IconButton(
                      icon: Icon(
                        isPlaying ? Icons.pause : Icons.play_arrow,
                        color: Colors.white,
                        size: 30,
                      ),
                      onPressed: () {
                        if (isPlaying) {
                          audioHandler.pause();
                        } else {
                          audioHandler.play();
                        }
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.skip_next,
                          color: Colors.white, size: 26),
                      onPressed: () => audioHandler.skipToNext(),
                    ),

                    const SizedBox(width: 4),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildArtwork(String url) {
    // Local file path (from local music page)
    if (url.isNotEmpty && !url.startsWith('http')) {
      return Image.asset(
        url,
        width: 70,
        height: 70,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _placeholderArt(),
      );
    }

    // Remote URL (from Firebase songs)
    if (url.isNotEmpty) {
      return Image.network(
        url,
        width: 70,
        height: 70,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _placeholderArt(),
      );
    }

    return _placeholderArt();
  }

  Widget _placeholderArt() {
    return Container(
      width: 70,
      height: 70,
      color: Colors.black26,
      child: const Icon(Icons.music_note, color: Colors.white, size: 30),
    );
  }
}