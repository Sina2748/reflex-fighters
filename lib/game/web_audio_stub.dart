import 'sound_backend.dart';

/// Away from the web (and in tests): flame_audio, as before.
SoundBackend createSoundBackend() => FlameAudioBackend();
