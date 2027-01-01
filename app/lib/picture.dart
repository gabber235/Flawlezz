import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as jpeg;
import 'package:image_picker/image_picker.dart';
import 'package:learner_ui/picture.dart';
import 'package:material_ui/material_ui.dart' show Icons;
import 'package:pasteboard/pasteboard.dart';

/// The longest side sent. More detail than this makes a turn slower and
/// dearer without helping the tutor read a page of handwriting.
const pictureSide = 1568;

/// Where a picture can come from on this device.
List<AttachmentSource> get pictureSources => [
  if (defaultTargetPlatform == TargetPlatform.iOS)
    AttachmentSource.picture(
      label: 'Take a photo',
      icon: Icons.photo_camera_outlined,
      take: () => _prepared(
        () async => (await ImagePicker().pickImage(
          source: ImageSource.camera,
          // Reading where and when a photo was taken needs access to all
          // photos.
          requestFullMetadata: false,
        ))?.readAsBytes(),
      ),
    ),
  const AttachmentSource(
    label: 'Choose pictures',
    icon: Icons.image_outlined,
    take: _pick,
  ),
];

/// The picture on the clipboard, such as a screenshot.
Future<Uint8List?> pastedPicture() => _prepared(() => Pasteboard.image);

/// A picture that was dropped. A drop can hold any kind of file.
Future<Uint8List> droppedPicture(XFile file) async {
  try {
    if (await file.length() > 100 * 1024 * 1024) throw PictureFailure.unusable;
    return await preparePicture(await file.readAsBytes());
  } on Exception {
    throw PictureFailure.unusable;
  }
}

Future<List<Reading>> _pick() async {
  try {
    final files = await ImagePicker().pickMultiImage(
      requestFullMetadata: false,
    );
    return [
      for (final file in files) pictureOf(() => _prepared(file.readAsBytes)),
    ];
  } on PlatformException {
    throw PictureFailure.unreadable;
  }
}

Future<Uint8List?> _prepared(Future<Uint8List?> Function() read) async {
  try {
    final file = await read();
    return file == null ? null : await preparePicture(file);
  } on PlatformException catch (error) {
    throw error.code == 'camera_access_denied'
        ? PictureFailure.blocked
        : PictureFailure.unreadable;
  } on PictureFailure {
    rethrow;
  } on Exception {
    throw PictureFailure.unreadable;
  }
}

/// A smaller JPEG of any picture this device can open. Drawing it anew also
/// leaves out what the file said about the place and time it was taken.
Future<Uint8List> preparePicture(Uint8List file) async {
  final ui.Image picture;
  try {
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(file),
      getTargetSize: (width, height) {
        final longest = width > height ? width : height;
        if (longest <= pictureSide) return const ui.TargetImageSize();
        // One side is enough. The other follows, whichever way it is turned.
        return width > height
            ? const ui.TargetImageSize(width: pictureSide)
            : const ui.TargetImageSize(height: pictureSide);
      },
    );
    picture = (await codec.getNextFrame()).image;
    codec.dispose();
  } on Exception {
    throw PictureFailure.unreadable;
  }
  final (width, height) = (picture.width, picture.height);
  final area = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
  final recorder = ui.PictureRecorder();
  // A drawing without a background is made for light paper.
  ui.Canvas(recorder)
    ..drawRect(area, ui.Paint()..color = const ui.Color(0xffffffff))
    ..drawImage(picture, ui.Offset.zero, ui.Paint());
  final drawing = recorder.endRecording();
  final flat = await drawing.toImage(width, height);
  final pixels = await flat.toByteData();
  drawing.dispose();
  picture.dispose();
  flat.dispose();
  if (pixels == null) throw PictureFailure.unreadable;
  return compute(_encode, (pixels.buffer, width, height));
}

Uint8List _encode((ByteBuffer, int, int) picture) => jpeg.encodeJpg(
  jpeg.Image.fromBytes(
    width: picture.$2,
    height: picture.$3,
    bytes: picture.$1,
    numChannels: 4,
  ),
  quality: 82,
);
