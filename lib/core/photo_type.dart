import 'dart:typed_data';

import 'package:battleplan/core/constants.g.dart';

/// What [bytes] are, by their first bytes, as one of [photoContentTypes]
/// (#131): JPEG, PNG, GIF, WebP, or HEIC/HEIF; null for anything else,
/// SVG included.
///
/// Uploads take only those types (storage.rules' isPhoto), so a picked
/// photo is labeled by what it is rather than by what the picker says: in
/// a browser, the picker redraws a photo it shrinks and can hand back the
/// redrawn PNG under the original's type (an AVIF or a BMP), which the
/// rules would refuse.
String? photoTypeOf(Uint8List bytes) {
  bool at(int offset, List<int> signature) {
    if (bytes.length < offset + signature.length) return false;
    for (var i = 0; i < signature.length; i++) {
      if (bytes[offset + i] != signature[i]) return false;
    }
    return true;
  }

  if (at(0, const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  if (at(0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
    return 'image/png';
  }
  // GIF87a or GIF89a.
  if (at(0, 'GIF8'.codeUnits)) return 'image/gif';
  if (at(0, 'RIFF'.codeUnits) && at(8, 'WEBP'.codeUnits)) return 'image/webp';
  // An ISO base media file (`ftyp` at 4) whose brand is HEIF's.
  if (at(4, 'ftyp'.codeUnits) && bytes.length >= 12) {
    final brand = String.fromCharCodes(bytes.sublist(8, 12));
    if (const [
      'heic',
      'heix',
      'heim',
      'heis',
      'hevc',
      'hevx',
    ].contains(brand)) {
      return 'image/heic';
    }
    if (const ['mif1', 'msf1'].contains(brand)) return 'image/heif';
  }
  return null;
}

/// [contentType] for a photo of [bytes] (#131): the type the bytes are,
/// else [contentType] if it's one uploads take, else JPEG, what the app's
/// pickers make.
String uploadPhotoType(Uint8List bytes, String? contentType) =>
    photoTypeOf(bytes) ??
    (photoContentTypes.contains(contentType) ? contentType! : 'image/jpeg');
