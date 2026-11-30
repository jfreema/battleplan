// Uploads take only real photo types (#131): the app labels a photo by what
// its bytes are, from the same list the rules take.

import 'dart:convert';
import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';
import 'package:battleplan/core/photo_type.dart';
import 'package:battleplan/core/services/photo_picker.dart';
import 'package:battleplan/features/documents/domain/document.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _bytes(List<int> start) =>
    Uint8List.fromList([...start, ...List.filled(16, 0)]);

Uint8List _ftyp(String brand) => _bytes([
  0, 0, 0, 0x18, ...'ftyp'.codeUnits, ...brand.codeUnits, 0, 0, 0, 0, //
]);

/// A picker that hands back [photo] labeled [type], as a browser's picker
/// labels a redrawn PNG with the original's type.
class _Picker implements PhotoPicker {
  new(this.photo, this.type);

  final Uint8List photo;
  final String type;

  @override
  Future<Uint8List?> pickProfilePhoto() async => photo;

  @override
  Future<List<PickedPhoto>> pickChatPhotos({int limit = 10}) async => [
    (bytes: photo, contentType: type),
  ];

  @override
  Future<PickedPhoto?> takeChatPhoto() async =>
      (bytes: photo, contentType: type);

  @override
  bool get canUseCamera => true;
}

void main() {
  final jpeg = _bytes([0xFF, 0xD8, 0xFF, 0xE0]);
  final png = _bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  final gif = _bytes('GIF89a'.codeUnits);
  final webp = _bytes([...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WEBP'.codeUnits]);
  final svg = Uint8List.fromList(
    utf8.encode('<svg xmlns="http://www.w3.org/2000/svg"><script/></svg>'),
  );

  test('the photo types are the six the app makes, with no SVG', () {
    expect(photoContentTypes, [
      'image/jpeg',
      'image/png',
      'image/gif',
      'image/webp',
      'image/heic',
      'image/heif',
    ]);
    // Every image a document can be is one of them (storage.rules'
    // isDocument takes photos by the same list).
    final documentImages = documentContentTypes.values
        .where((t) => t.startsWith('image/'))
        .toSet();
    expect(photoContentTypes, containsAll(documentImages));
  });

  test('a photo is known by its first bytes', () {
    expect(photoTypeOf(jpeg), 'image/jpeg');
    expect(photoTypeOf(png), 'image/png');
    expect(photoTypeOf(gif), 'image/gif');
    expect(photoTypeOf(_bytes('GIF87a'.codeUnits)), 'image/gif');
    expect(photoTypeOf(webp), 'image/webp');
    expect(photoTypeOf(_ftyp('heic')), 'image/heic');
    expect(photoTypeOf(_ftyp('heix')), 'image/heic');
    expect(photoTypeOf(_ftyp('mif1')), 'image/heif');
    // Not a photo type the uploads take: SVG, a video, a BMP, too short.
    expect(photoTypeOf(svg), isNull);
    expect(photoTypeOf(_ftyp('mp42')), isNull);
    expect(photoTypeOf(_bytes('BM'.codeUnits)), isNull);
    expect(photoTypeOf(Uint8List.fromList([0xFF, 0xD8])), isNull);
    for (final type in [
      for (final b in [jpeg, png, gif, webp, _ftyp('heic'), _ftyp('mif1')])
        photoTypeOf(b),
    ]) {
      expect(photoContentTypes, contains(type));
    }
  });

  test("an upload's type is what the bytes are, else a type the uploads "
      'take, else JPEG; never SVG', () {
    expect(uploadPhotoType(png, 'image/avif'), 'image/png');
    expect(uploadPhotoType(jpeg, 'image/svg+xml'), 'image/jpeg');
    expect(uploadPhotoType(svg, 'image/svg+xml'), 'image/jpeg');
    expect(uploadPhotoType(_bytes([1, 2, 3]), 'image/heic'), 'image/heic');
    expect(uploadPhotoType(_bytes([1, 2, 3]), null), 'image/jpeg');
  });

  test(
    'every chat photo the picker hands over is labeled by what it is',
    () async {
      final picker = LocationStrippingPhotoPicker(_Picker(png, 'image/avif'));
      expect((await picker.pickChatPhotos()).single.contentType, 'image/png');
      expect((await picker.takeChatPhoto())!.contentType, 'image/png');
      final svgPicker = LocationStrippingPhotoPicker(
        _Picker(svg, 'image/svg+xml'),
      );
      expect(
        (await svgPicker.pickChatPhotos()).single.contentType,
        isNot('image/svg+xml'),
      );
    },
  );
}
