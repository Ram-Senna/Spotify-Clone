import 'package:audio_service/audio_service.dart';
import 'package:audioplayers/audioplayers.dart';

class MyAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioPlayer _player = AudioPlayer();

  // Queue management
  List<Map<String, String>> _queue = [];
  int _currentIndex = 0;

  // ✅ Track whether the user explicitly stopped playback
  bool _userStopped = false;

  MyAudioHandler() {
    // 1. Listen to player state and update notification controls
    _player.onPlayerStateChanged.listen((state) {
      final isPlaying = state == PlayerState.playing;

      playbackState.add(playbackState.value.copyWith(
        playing: isPlaying,
        controls: [
          MediaControl.skipToPrevious,
          isPlaying ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.play,
          MediaAction.pause,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: state == PlayerState.completed
            ? AudioProcessingState.completed
            : state == PlayerState.playing || state == PlayerState.paused
                ? AudioProcessingState.ready
                : AudioProcessingState.idle,
      ));
    });

    // 2. Update media item duration when it becomes known
    _player.onDurationChanged.listen((d) {
      final item = mediaItem.value;
      if (item != null) mediaItem.add(item.copyWith(duration: d));
    });

    // 3. Keep notification seek bar in sync with position
    _player.onPositionChanged.listen((p) {
      playbackState.add(playbackState.value.copyWith(updatePosition: p));
    });

    // 4. When song ends, auto-play next ONLY if user hasn't stopped
    _player.onPlayerComplete.listen((_) {
      playbackState.add(playbackState.value.copyWith(
        playing: false,
        processingState: AudioProcessingState.completed,
      ));

      // ✅ Don't auto-skip if the user explicitly stopped
      if (!_userStopped) {
        skipToNext();
      }
    });
  }

  // --- Queue Management ---

  void setQueue(List<Map<String, String>> songs, int startIndex) {
    _queue = songs;
    _currentIndex = startIndex.clamp(0, songs.isEmpty ? 0 : songs.length - 1);
  }

  int get currentIndex => _currentIndex;
  int get queueLength => _queue.length;

  // --- Core Playback ---

  Future<void> playSong(
    String url,
    String title,
    String artist,
    String artUrl,
  ) async {
    if (url.isEmpty) return;

    // ✅ Reset the stopped flag when a new song is intentionally played
    _userStopped = false;

    mediaItem.add(MediaItem(
      id: url,
      album: 'Spotify App',
      title: title,
      artist: artist,
      artUri: artUrl.isNotEmpty ? Uri.tryParse(artUrl) : null,
    ));

    await _player.stop();

    if (url.startsWith('content://')) {
      await _player.play(DeviceFileSource(url));
    } else if (url.startsWith('file://')) {
      final path = url.replaceFirst('file://', '');
      await _player.play(DeviceFileSource(path));
    } else if (url.startsWith('/')) {
      await _player.play(DeviceFileSource(url));
    } else {
      await _player.play(UrlSource(url));
    }
  }

  // --- audio_service overrides ---

  @override
  Future<void> play() async {
    // ✅ Reset stopped flag when user resumes
    _userStopped = false;
    await _player.resume();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> stop() async {
    // ✅ Mark as user-stopped so onPlayerComplete won't auto-skip
    _userStopped = true;
    await _player.stop();

    // ✅ Set state to idle so the notification dismisses cleanly
    playbackState.add(playbackState.value.copyWith(
      playing: false,
      processingState: AudioProcessingState.idle,
      controls: [],
    ));

    await super.stop();
  }

  @override
  Future<void> skipToNext() async {
    if (_queue.isEmpty || _currentIndex >= _queue.length - 1) return;
    _currentIndex++;
    final next = _queue[_currentIndex];
    await playSong(
      next['url'] ?? '',
      next['title'] ?? 'Unknown',
      next['artist'] ?? 'Unknown Artist',
      next['artUrl'] ?? '',
    );
  }

  @override
  Future<void> skipToPrevious() async {
    final position = await _player.getCurrentPosition() ?? Duration.zero;
    if (position.inSeconds > 3) {
      await _player.seek(Duration.zero);
      return;
    }

    if (_queue.isEmpty || _currentIndex <= 0) return;
    _currentIndex--;
    final prev = _queue[_currentIndex];
    await playSong(
      prev['url'] ?? '',
      prev['title'] ?? 'Unknown',
      prev['artist'] ?? 'Unknown Artist',
      prev['artUrl'] ?? '',
    );
  }

  // --- Cleanup ---

  @override
  Future<void> onTaskRemoved() async {
    // ✅ App swiped away — stop everything cleanly, don't restart
    _userStopped = true;
    await _player.stop();
    await _player.dispose();
    await super.stop();
  }

  @override
  Future<void> onNotificationDeleted() async {
    // ✅ Notification dismissed — stop cleanly
    _userStopped = true;
    await _player.stop();
    await super.stop();
  }
}