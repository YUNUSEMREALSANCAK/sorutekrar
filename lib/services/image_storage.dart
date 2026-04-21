import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Galeriden kopyalanan görselleri uygulama dizininde tutar (tamamen yerel).
class ImageStorage {
  ImageStorage._();

  static final ImageStorage instance = ImageStorage._();

  Directory? _dir;

  Future<void> init() async {
    final base = await getApplicationDocumentsDirectory();
    _dir = Directory(p.join(base.path, 'sorutekrar_photos'));
    await _dir!.create(recursive: true);
  }

  Directory get directory {
    final d = _dir;
    if (d == null) throw StateError('ImageStorage.init() çağrılmadı');
    return d;
  }

  String pathForFileName(String fileName) => p.join(directory.path, fileName);

  /// Dosyanın MD5 hash'ini döndürür. Kopyalamadan önce duplicate kontrolü için kullanılır.
  Future<String> computeHash(String sourcePath) async {
    final bytes = await File(sourcePath).readAsBytes();
    return md5.convert(bytes).toString();
  }

  Future<String> copyFromXFile(String sourcePath) async {
    final ext = p.extension(sourcePath).toLowerCase();
    final safeExt = ext.isNotEmpty && ext.length <= 6 ? ext : '.jpg';
    final name = '${const Uuid().v4()}$safeExt';
    final out = File(pathForFileName(name));
    await File(sourcePath).copy(out.path);
    return name;
  }

  Future<void> deleteFile(String fileName) async {
    final f = File(pathForFileName(fileName));
    if (await f.exists()) await f.delete();
  }
}
