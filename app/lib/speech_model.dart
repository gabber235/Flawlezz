import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// One file of a speech model, with the size and SHA-256 it must have.
typedef ModelFile = ({String name, int size, String sha256});

enum ModelFailure implements Exception {
  stopped('The download stopped. Try again to continue where it stopped.'),
  damaged('Flawlezz removed a damaged file. Try again to download it again.'),
  full(
    'There isn’t enough disk space for speech recognition. Free up about '
    '2.7 GB and try again.',
  );

  const ModelFailure(this.message);
  final String message;
}

/// A speech model on this computer. Its folder appears only once every file is
/// here and intact; until then they collect in a `.partial` folder beside it.
class SpeechModel {
  const SpeechModel(this.source, this.files);

  final Uri source;
  final List<ModelFile> files;

  int get size => files.fold(0, (sum, file) => sum + file.size);

  /// Fluid Speech Pro (CC BY 4.0), the model the Mac app uses, in full
  /// precision. To move to another revision, change the source and every size
  /// and hash together.
  static final fluidSpeechPro = SpeechModel(
    Uri.parse(
      'https://huggingface.co/FluidVoice-Labs/fluid-speech-pro-onnx/resolve/'
      'fa588e9f87f1b9ad0ca2e2d8f7eaf84dc3803581/',
    ),
    const [
      (
        name: 'vocab.txt',
        size: 93939,
        sha256:
            'd58544679ea4bc6ac563d1f545eb7d474bd6cfa467f0a6e2c1dc1c7d37e3c35d',
      ),
      (
        name: 'joiner.onnx',
        size: 2059,
        sha256:
            '804d96cc825caf82aebb80d5e235ffc15bdad36a822250126e26b5e7177d87c6',
      ),
      (
        name: 'joiner.onnx.data',
        size: 25295360,
        sha256:
            '4084db023c04482870ca8aaaaa4a7b92d2ce7c9f6ddd8d762d21fb5552271fe4',
      ),
      (
        name: 'decoder.onnx',
        size: 4743,
        sha256:
            '1bab5e3c5fbdba509a979e6df2090ae310829f8be72efa5e26dc5410ada1e494',
      ),
      (
        name: 'decoder.onnx.data',
        size: 47251456,
        sha256:
            '632c3cbf59d3e52d2f7f4dda3bf8e28c045f7a3bb3dbef0f44529ba63926efaa',
      ),
      (
        name: 'encoder-model.onnx',
        size: 895723,
        sha256:
            '60631ef8cb1df07efe6e1998b56ac0fb2fda870585fefcf4948ace6bbf361b89',
      ),
      (
        name: 'encoder-model.onnx.data',
        size: 2594971648,
        sha256:
            'c350bf36065c3b076429d1dd458c86952d5aed49d8cfba6da803944bc60cf58e',
      ),
    ],
  );

  /// Makes sure the model is in [folder]. Downloads only what is missing and
  /// goes on where an earlier download stopped. [progress] hears which part is
  /// here, from 0 to 1. It stops when [unwanted] completes, as a broken
  /// download does. Throws a [ModelFailure].
  Future<void> install(
    Directory folder,
    void Function(double part) progress, {
    Future<void>? unwanted,
  }) async {
    if (await _complete(folder)) return;
    final news = ReceivePort();
    // Apart from the screen, where it would only get a turn between frames.
    await Isolate.spawn(_installApart, (
      this,
      folder.path,
      news.sendPort,
    ), onExit: news.sendPort);
    await for (final message in news) {
      switch (message) {
        case final SendPort stop:
          unawaited(unwanted?.then((_) => stop.send(null)));
        case final double part:
          progress(part);
        case final ModelFailure failure:
          throw failure;
        case true:
          return;
        // It ended without a word.
        default:
          throw ModelFailure.stopped;
      }
    }
  }

  static Future<void> _installApart(
    (SpeechModel, String, SendPort) from,
  ) async {
    final (model, folder, news) = from;
    final unwanted = Completer<void>();
    final stop = ReceivePort()..listen((_) => unwanted.complete());
    news.send(stop.sendPort);
    try {
      await model._install(Directory(folder), news.send, unwanted.future);
      news.send(true);
    } on ModelFailure catch (failure) {
      news.send(failure);
    } finally {
      stop.close();
    }
  }

  Future<void> _install(
    Directory folder,
    void Function(double part) progress,
    Future<void> unwanted,
  ) async {
    final partial = Directory('${folder.path}.partial');
    RandomAccessFile? alone;
    try {
      await partial.create(recursive: true);
      // Another window of the app may be downloading it too.
      alone = await File('${folder.path}.lock').open(mode: FileMode.write);
      await alone.lock(FileLock.blockingExclusive);
      if (await _complete(folder)) return;
      await partial.create();
      final whole = size;
      var before = 0;
      for (final file in files) {
        final at = File('${partial.path}${Platform.pathSeparator}${file.name}');
        await _fetch(
          file,
          at,
          (here) => progress((before + here) / whole),
          unwanted,
        );
        before += file.size;
      }
      if (await folder.exists()) await folder.delete(recursive: true);
      await partial.rename(folder.path);
    } on ModelFailure {
      rethrow;
    } on FileSystemException catch (error) {
      debugPrint('The speech model could not be saved: $error');
      throw _isFull(error) ? ModelFailure.full : ModelFailure.stopped;
    } on Exception catch (error) {
      debugPrint('The speech model did not arrive: $error');
      throw ModelFailure.stopped;
    } finally {
      await alone?.close();
    }
  }

  /// Every file was checked before the folder got its name, so its size tells
  /// enough. Reading 2.7 GB again would hold up every first word.
  Future<bool> _complete(Directory folder) async {
    for (final file in files) {
      final at = File('${folder.path}${Platform.pathSeparator}${file.name}');
      if (!await at.exists() || await at.length() != file.size) return false;
    }
    return true;
  }

  Future<void> _fetch(
    ModelFile file,
    File at,
    void Function(int) here,
    Future<void> unwanted,
  ) async {
    var have = await at.exists() ? await at.length() : 0;
    if (have < file.size) {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 20);
      unawaited(unwanted.then((_) => client.close(force: true)));
      final block = BytesBuilder(copy: false);
      final out = await at.open(mode: FileMode.append);
      try {
        final request = await client.getUrl(source.resolve(file.name));
        // Sizes and places in the file count bytes as they are.
        request.headers.set('accept-encoding', 'identity');
        if (have > 0) request.headers.set('range', 'bytes=$have-');
        final response = await request.close();
        if (response.statusCode != (have > 0 ? 206 : 200)) {
          throw const HttpException('Unexpected answer');
        }
        await for (final piece in response.timeout(
          const Duration(seconds: 30),
        )) {
          block.add(piece);
          have += piece.length;
          if (have > file.size) break;
          if (block.length < _block) continue;
          await out.writeFrom(block.takeBytes());
          here(have);
        }
        await out.writeFrom(block.takeBytes());
      } finally {
        client.close(force: true);
        await out.close();
      }
      if (have < file.size) throw ModelFailure.stopped;
    }
    here(file.size);
    if ('${await sha256.bind(at.openRead()).first}' != file.sha256) {
      await at.delete();
      throw ModelFailure.damaged;
    }
  }

  /// Waiting for the disk after every little piece makes a download crawl.
  static const _block = 1 << 20;

  static bool _isFull(FileSystemException error) => const [
    28, // ENOSPC
    39, // ERROR_HANDLE_DISK_FULL
    112, // ERROR_DISK_FULL
  ].contains(error.osError?.errorCode);
}
