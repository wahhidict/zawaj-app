import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Plays the two original, bundled Mawadda chat cues.
class ChatSoundService {
  ChatSoundService._();

  static final ChatSoundService instance = ChatSoundService._();

  static const _enabledKey = 'mawadda_chat_sounds_enabled';

  final AudioPlayer _sendPlayer = AudioPlayer();
  final AudioPlayer _receivePlayer = AudioPlayer();
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  Future<void>? _initialization;
  bool _enabled = true;

  bool get enabled => _enabled;

  Future<void> initialize() {
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      _enabled = await _preferences.getBool(_enabledKey) ?? true;
    } catch (_) {
      // Sound remains enabled by default if local preferences cannot be read.
      _enabled = true;
    }

    await Future.wait([
      _sendPlayer.setReleaseMode(ReleaseMode.stop),
      _receivePlayer.setReleaseMode(ReleaseMode.stop),
    ]);
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    try {
      await _preferences.setBool(_enabledKey, value);
    } catch (_) {
      // The in-memory setting still applies for this app session.
    }

    if (!value) {
      await Future.wait([_sendPlayer.stop(), _receivePlayer.stop()]);
    }
  }

  Future<void> playSend() => _play(
        _sendPlayer,
        'audio/mawadda_send.ogg',
      );

  Future<void> playReceive() => _play(
        _receivePlayer,
        'audio/mawadda_receive.ogg',
      );

  Future<void> _play(AudioPlayer player, String asset) async {
    if (!_enabled) return;
    try {
      await player.stop();
      await player.play(AssetSource(asset), volume: 0.38);
    } catch (_) {
      // A sound failure must never interrupt sending or receiving messages.
    }
  }

  Future<void> dispose() async {
    await Future.wait([_sendPlayer.dispose(), _receivePlayer.dispose()]);
  }
}
