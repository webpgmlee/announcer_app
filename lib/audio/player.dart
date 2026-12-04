import 'package:just_audio/just_audio.dart';

abstract class Player {
  /// [path]를 (필요하면 불러와서) 지금 위치부터 재생한다. 끝까지 들은 뒤라면 처음부터.
  Future<void> play(String path);
  Future<void> pause();

  /// [path]를 (필요하면 불러와서) [to] 위치로 옮긴다. 재생 중이면 그 자리부터 이어서 재생한다.
  Future<void> seek(String path, Duration to);
  Stream<Duration> get position;
  Stream<bool> get playing;

  /// 끝까지 재생했을 때.
  Stream<void> get completed;
  Future<void> dispose();
}

class JustAudioPlayer implements Player {
  final _player = AudioPlayer();
  String? _loaded;

  Future<void> _load(String path) async {
    if (_loaded == path) return;
    await _player.setFilePath(path);
    _loaded = path;
  }

  @override
  Future<void> play(String path) async {
    await _load(path);
    if (_player.processingState == ProcessingState.completed) {
      await _player.seek(Duration.zero);
    }
    // play()는 재생이 끝날 때 완료되므로 기다리지 않는다.
    _player.play();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(String path, Duration to) async {
    await _load(path);
    await _player.seek(to);
  }

  @override
  Stream<Duration> get position => _player.positionStream;

  @override
  Stream<bool> get playing => _player.playingStream;

  @override
  Stream<void> get completed => _player.processingStateStream
      .where((s) => s == ProcessingState.completed)
      .map((_) {});

  @override
  Future<void> dispose() => _player.dispose();
}
