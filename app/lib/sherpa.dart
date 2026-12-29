/// The part of sherpa-onnx (Apache 2.0, k2-fsa) this app calls: a transducer
/// that recognizes a piece of speech in one go.
///
/// Its Dart package also brings the engine to macOS, iPhone and the browser,
/// which have their own way to recognize speech. So only the packages with the
/// libraries for Linux and Windows are used, and the structs below are copied
/// from sherpa_onnx 2.0.4. They have to match those libraries exactly, which
/// is why pubspec.yaml pins one version. Change both together.
library;

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

/// A loaded recognizer. It works on the thread that calls it, so keep it in an
/// isolate of its own.
class Sherpa {
  /// Loads the model in the folder [model]. [libraries] is the folder with the
  /// engine, for a program that does not have it built in.
  factory Sherpa(String model, {String? libraries}) {
    final folder =
        libraries ??
        (Platform.isWindows
            ? File(Platform.resolvedExecutable).parent.path
            : null);
    DynamicLibrary open(String name) => DynamicLibrary.open(
      folder == null ? name : '$folder${Platform.pathSeparator}$name',
    );
    // Windows has an older onnxruntime.dll of its own, which the engine would
    // take unless the right one is loaded already.
    if (Platform.isWindows) open('onnxruntime.dll');
    final engine = open(
      Platform.isWindows ? 'sherpa-onnx-c-api.dll' : 'libsherpa-onnx-c-api.so',
    );
    return using((memory) {
      Pointer<Utf8> text(String value) => value.toNativeUtf8(allocator: memory);
      Pointer<Utf8> file(String name) =>
          text('$model${Platform.pathSeparator}$name');
      final none = text('');
      // Zeroed, which is what the engine reads as "not used".
      final config = memory<_OfflineRecognizerConfig>();
      config.ref
        ..feat.sampleRate = 16000
        ..feat.featureDim = 80
        ..decodingMethod = text('greedy_search')
        ..maxActivePaths = 4
        ..model.tokens = file('vocab.txt')
        ..model.modelType = text('nemo_transducer')
        ..model.provider = text('cpu')
        ..model.modelingUnit = none
        ..model.bpeVocab = none
        ..model.transducer.encoder = file('encoder-model.onnx')
        ..model.transducer.decoder = file('decoder.onnx')
        ..model.transducer.joiner = file('joiner.onnx')
        // More threads than this gain little and slow down everything else.
        ..model.numThreads = (Platform.numberOfProcessors ~/ 2).clamp(1, 4);
      final recognizer = engine
          .lookupFunction<
            Pointer<Void> Function(Pointer<_OfflineRecognizerConfig>),
            Pointer<Void> Function(Pointer<_OfflineRecognizerConfig>)
          >('SherpaOnnxCreateOfflineRecognizer')(config);
      if (recognizer == nullptr) {
        throw StateError('The speech model could not be loaded');
      }
      return Sherpa._(engine, recognizer);
    });
  }

  Sherpa._(this._engine, this._recognizer);

  final DynamicLibrary _engine;
  final Pointer<Void> _recognizer;

  late final _open = _engine
      .lookupFunction<
        Pointer<Void> Function(Pointer<Void>),
        Pointer<Void> Function(Pointer<Void>)
      >('SherpaOnnxCreateOfflineStream');
  late final _accept = _engine
      .lookupFunction<
        Void Function(Pointer<Void>, Int32, Pointer<Float>, Int32),
        void Function(Pointer<Void>, int, Pointer<Float>, int)
      >('SherpaOnnxAcceptWaveformOffline');
  late final _decode = _engine
      .lookupFunction<
        Void Function(Pointer<Void>, Pointer<Void>),
        void Function(Pointer<Void>, Pointer<Void>)
      >('SherpaOnnxDecodeOfflineStream');
  late final _result = _engine
      .lookupFunction<
        Pointer<Utf8> Function(Pointer<Void>),
        Pointer<Utf8> Function(Pointer<Void>)
      >('SherpaOnnxGetOfflineStreamResultAsJson');
  late final _forget = _engine
      .lookupFunction<
        Void Function(Pointer<Utf8>),
        void Function(Pointer<Utf8>)
      >('SherpaOnnxDestroyOfflineStreamResultJson');
  late final _close = _engine
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('SherpaOnnxDestroyOfflineStream');

  /// What is said in [samples], 16 kHz mono.
  String write(Int16List samples) {
    final stream = _open(_recognizer);
    try {
      using((memory) {
        final sound = memory<Float>(samples.length);
        final values = sound.asTypedList(samples.length);
        for (var i = 0; i < samples.length; i++) {
          values[i] = samples[i] / 32768;
        }
        _accept(stream, 16000, sound, samples.length);
      });
      _decode(_recognizer, stream);
      final json = _result(stream);
      try {
        final said = jsonDecode(json.toDartString()) as Map;
        return (said['text'] as String).trim();
      } finally {
        _forget(json);
      }
    } finally {
      _close(stream);
    }
  }

  void close() =>
      _engine.lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('SherpaOnnxDestroyOfflineRecognizer')(_recognizer);
}

final class _OfflineRecognizerConfig extends Struct {
  external _FeatureConfig feat;
  external _OfflineModelConfig model;
  external _OfflineLMConfig lm;
  external Pointer<Utf8> decodingMethod;

  @Int32()
  external int maxActivePaths;

  external Pointer<Utf8> hotwordsFile;

  @Float()
  external double hotwordsScore;

  external Pointer<Utf8> ruleFsts;
  external Pointer<Utf8> ruleFars;

  @Float()
  external double blankPenalty;
  external _HomophoneReplacerConfig hr;
  external _OfflineCtcFstDecoderConfig ctcFstDecoderConfig;
}

final class _FeatureConfig extends Struct {
  @Int32()
  external int sampleRate;

  @Int32()
  external int featureDim;
}

final class _OfflineModelConfig extends Struct {
  external _OfflineTransducerModelConfig transducer;
  external _OfflineParaformerModelConfig paraformer;
  external _OfflineNemoEncDecCtcModelConfig nemoCtc;
  external _OfflineWhisperModelConfig whisper;
  external _OfflineTdnnModelConfig tdnn;

  external Pointer<Utf8> tokens;

  @Int32()
  external int numThreads;

  @Int32()
  external int debug;

  external Pointer<Utf8> provider;

  external Pointer<Utf8> modelType;
  external Pointer<Utf8> modelingUnit;
  external Pointer<Utf8> bpeVocab;
  external Pointer<Utf8> telespeechCtc;

  external _OfflineSenseVoiceModelConfig senseVoice;
  external _OfflineMoonshineModelConfig moonshine;
  external _OfflineFireRedAsrModelConfig fireRedAsr;
  external _OfflineDolphinModelConfig dolphin;
  external _OfflineZipformerCtcModelConfig zipformerCtc;
  external _OfflineCanaryModelConfig canary;
  external _OfflineWenetCtcModelConfig wenetCtc;
  external _OfflineOmnilingualAsrCtcModelConfig omnilingual;
  external _OfflineMedAsrCtcModelConfig medasr;
  external _OfflineFunAsrNanoModelConfig funasrNano;
  external _OfflineFireRedAsrCtcModelConfig fireRedAsrCtc;
  external _OfflineQwen3AsrModelConfig qwen3Asr;
  external _OfflineCohereTranscribeModelConfig cohereTranscribe;
  external _OfflineW2vBertCtcModelConfig w2vBertCtc;
  external _KaldiModelConfig kaldi;
}

final class _OfflineLMConfig extends Struct {
  external Pointer<Utf8> model;

  @Float()
  external double scale;
}

final class _HomophoneReplacerConfig extends Struct {
  external Pointer<Utf8> dictDir;
  external Pointer<Utf8> lexicon;
  external Pointer<Utf8> ruleFsts;
}

final class _OfflineCtcFstDecoderConfig extends Struct {
  external Pointer<Utf8> graph;

  @Int32()
  external int maxActive;
}

final class _OfflineTransducerModelConfig extends Struct {
  external Pointer<Utf8> encoder;
  external Pointer<Utf8> decoder;
  external Pointer<Utf8> joiner;
}

final class _OfflineParaformerModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class _OfflineNemoEncDecCtcModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class _OfflineWhisperModelConfig extends Struct {
  external Pointer<Utf8> encoder;
  external Pointer<Utf8> decoder;
  external Pointer<Utf8> language;
  external Pointer<Utf8> task;

  @Int32()
  external int tailPaddings;

  @Int32()
  external int enableTokenTimestamps;

  @Int32()
  external int enableSegmentTimestamps;
}

final class _OfflineTdnnModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class _OfflineSenseVoiceModelConfig extends Struct {
  external Pointer<Utf8> model;
  external Pointer<Utf8> language;

  @Int32()
  external int useInverseTextNormalization;
}

final class _OfflineMoonshineModelConfig extends Struct {
  external Pointer<Utf8> preprocessor;
  external Pointer<Utf8> encoder;
  external Pointer<Utf8> uncachedDecoder;
  external Pointer<Utf8> cachedDecoder;
  external Pointer<Utf8> mergedDecoder;
}

final class _OfflineFireRedAsrModelConfig extends Struct {
  external Pointer<Utf8> encoder;
  external Pointer<Utf8> decoder;
}

final class _OfflineDolphinModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class _OfflineZipformerCtcModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class _OfflineCanaryModelConfig extends Struct {
  external Pointer<Utf8> encoder;
  external Pointer<Utf8> decoder;
  external Pointer<Utf8> srcLang;
  external Pointer<Utf8> tgtLang;

  @Int32()
  external int usePnc;
}

final class _OfflineWenetCtcModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class _OfflineOmnilingualAsrCtcModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class _OfflineMedAsrCtcModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class _OfflineFunAsrNanoModelConfig extends Struct {
  external Pointer<Utf8> encoderAdaptor;
  external Pointer<Utf8> llm;
  external Pointer<Utf8> embedding;
  external Pointer<Utf8> tokenizer;
  external Pointer<Utf8> systemPrompt;
  external Pointer<Utf8> userPrompt;

  @Int32()
  external int maxNewTokens;

  @Float()
  external double temperature;

  @Float()
  external double topP;

  @Int32()
  external int seed;

  external Pointer<Utf8> language;

  @Int32()
  external int itn;

  external Pointer<Utf8> hotwords;
}

final class _OfflineFireRedAsrCtcModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class _OfflineQwen3AsrModelConfig extends Struct {
  external Pointer<Utf8> convFrontend;
  external Pointer<Utf8> encoder;
  external Pointer<Utf8> decoder;
  external Pointer<Utf8> tokenizer;

  @Int32()
  external int maxTotalLen;

  @Int32()
  external int maxNewTokens;

  @Float()
  external double temperature;

  @Float()
  external double topP;

  @Int32()
  external int seed;

  external Pointer<Utf8> hotwords;
}

final class _OfflineCohereTranscribeModelConfig extends Struct {
  external Pointer<Utf8> encoder;
  external Pointer<Utf8> decoder;
  external Pointer<Utf8> language;

  @Int32()
  external int usePunct;

  @Int32()
  external int useItn;
}

final class _OfflineW2vBertCtcModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class _KaldiModelConfig extends Struct {
  external Pointer<Utf8> modelDir;
}
