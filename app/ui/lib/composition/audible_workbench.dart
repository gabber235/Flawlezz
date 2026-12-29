import 'dart:async';

import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:material_ui/material_ui.dart';

import 'workbench.dart';

/// Device audio belongs to the host. A saved circuit never starts a sound.
class AudibleWorkbench extends StatefulWidget {
  const AudibleWorkbench({
    super.key,
    this.initialScene,
    this.onSave,
    this.readOnly = false,
  });

  final String? initialScene;
  final ValueChanged<String>? onSave;
  final bool readOnly;

  @override
  State<AudibleWorkbench> createState() => _AudibleWorkbenchState();
}

class _AudibleWorkbenchState extends State<AudibleWorkbench> {
  late final tone = BenchTone(_Sine.open, () {
    if (mounted) setState(() => failed = true);
  });
  bool failed = false;

  @override
  void dispose() {
    tone.set(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CircuitWorkbench(
    initialScene: widget.initialScene,
    onSave: widget.readOnly ? null : widget.onSave,
    readOnly: widget.readOnly,
    onTone: failed ? null : tone.set,
  );
}

abstract interface class ToneVoice {
  void tune(double hz);
  Future<void> close();
}

/// One voice at a time. While an output device is starting, only the most
/// recent pitch matters. Muting before it is ready must never play a note.
class BenchTone {
  BenchTone(this.open, this.onFailure);
  final Future<ToneVoice> Function() open;
  final VoidCallback onFailure;
  ToneVoice? _voice;
  double? _pitch;
  bool _busy = false;
  bool _failed = false;

  void set(double? hz) {
    if (_failed) return;
    _pitch = hz != null && hz >= 110 && hz <= 1320 ? hz : null;
    if (!_busy) unawaited(_sync());
  }

  Future<void> _sync() async {
    _busy = true;
    try {
      while (true) {
        if (_pitch == null) {
          if (_voice == null) break;
          final old = _voice!;
          _voice = null;
          await old.close();
        } else if (_voice == null) {
          _voice = await open();
        } else {
          _voice!.tune(_pitch!);
          break;
        }
      }
    } catch (_) {
      // A missing audio driver or native library must leave the meter usable.
      _failed = true;
      try {
        await _voice?.close();
      } catch (_) {
        // A disconnected device may also refuse cleanup.
      }
      _voice = null;
      onFailure();
    } finally {
      _busy = false;
    }
  }
}

class _Sine implements ToneVoice {
  _Sine(this.audio, this.source);
  final SoLoud audio;
  final AudioSource source;
  bool started = false;
  static Future<void>? _starting;

  static Future<ToneVoice> open() async {
    final audio = SoLoud.instance;
    if (!audio.isInitialized) {
      await (_starting ??= audio.init().whenComplete(() => _starting = null));
    }
    return _Sine(audio, await audio.loadWaveform(WaveForm.sin, false, 1, 0));
  }

  @override
  void tune(double hz) {
    audio.setWaveformFreq(source, hz);
    if (!started) {
      audio.play(source, volume: .06, fadeIn: const Duration(milliseconds: 15));
      started = true;
    }
  }

  @override
  Future<void> close() =>
      audio.disposeSource(source, fadeOut: const Duration(milliseconds: 12));
}
