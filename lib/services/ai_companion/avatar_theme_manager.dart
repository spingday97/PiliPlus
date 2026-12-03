import 'dart:io';

import 'package:PiliPlus/services/ai_companion/ai_config.dart';
import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/painting.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';

class AiAvatarThemeInfo {
  final String name;
  final int moodCount;
  final String? previewPath;

  const AiAvatarThemeInfo({
    required this.name,
    required this.moodCount,
    this.previewPath,
  });
}

abstract final class AiAvatarThemeManager {
  static const List<String> moodKeys = [
    'idle',
    'laugh',
    'shock',
    'smug',
    'drag',
    'peek',
    'peek_bottom',
  ];

  static final RxInt themeVersion = 0.obs;
  static String? cachedRootPath;

  static Future<String> init() async {
    if (cachedRootPath != null) return cachedRootPath!;
    final doc = await getApplicationDocumentsDirectory();
    final dir = Directory('${doc.path}/ai_avatar_themes');
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    cachedRootPath = dir.path;
    themeVersion.value++;
    return dir.path;
  }

  static File? resolveCustomFile(String moodKey, String activeTheme) {
    final root = cachedRootPath;
    if (root == null || activeTheme.trim().isEmpty) return null;
    final f = File('$root/$activeTheme/$moodKey.webp');
    return f.existsSync() ? f : null;
  }

  static Future<List<AiAvatarThemeInfo>> listThemes() async {
    final root = await init();
    final dir = Directory(root);
    if (!dir.existsSync()) return const [];
    final out = <AiAvatarThemeInfo>[];
    for (final ent in dir.listSync()) {
      if (ent is Directory) {
        final name = ent.path.split(Platform.pathSeparator).last;
        int count = 0;
        String? preview;
        for (final k in moodKeys) {
          final f = File('${ent.path}/$k.webp');
          if (f.existsSync()) {
            count++;
            preview ??= f.path;
          }
        }
        final idleF = File('${ent.path}/idle.webp');
        if (idleF.existsSync()) preview = idleF.path;
        if (count > 0) {
          out.add(AiAvatarThemeInfo(
            name: name,
            moodCount: count,
            previewPath: preview,
          ));
        }
      }
    }
    out.sort((a, b) => a.name.compareTo(b.name));
    return out;
  }

  static Future<String?> importZipTheme() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
    if (picked.isEmpty) return null;
    final file = picked.first;
    final String? p = file.path;
    final bytes = (p != null && p.isNotEmpty) ? await File(p).readAsBytes() : null;
    if (bytes == null || bytes.isEmpty) {
      throw Exception('无法读取压缩包内容');
    }

    var rawName = file.name.replaceAll(RegExp(r'\.zip$', caseSensitive: false), '');
    rawName = rawName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    if (rawName.isEmpty) {
      rawName = 'theme_${DateTime.now().millisecondsSinceEpoch}';
    }

    final root = await init();
    final targetDir = Directory('$root/$rawName');
    if (targetDir.existsSync()) {
      await targetDir.delete(recursive: true);
    }
    await targetDir.create(recursive: true);

    final archive = ZipDecoder().decodeBytes(bytes);
    int saved = 0;
    for (final entry in archive) {
      if (!entry.isFile) continue;
      final base = entry.name.split('/').last.split('\\').last.trim().toLowerCase();
      for (final k in moodKeys) {
        if (base == '$k.webp') {
          final outF = File('${targetDir.path}/$k.webp');
          await outF.writeAsBytes(entry.content as List<int>, flush: true);
          saved++;
          break;
        }
      }
    }

    if (saved == 0) {
      await targetDir.delete(recursive: true);
      throw Exception('压缩包内未找到 idle/laugh/shock/smug/drag/peek/peek_bottom.webp');
    }

    await selectTheme(rawName);
    return rawName;
  }

  static Future<void> selectTheme(String themeName) async {
    await init();
    final cfg = AiCompanionStorage.loadConfig();
    await AiCompanionStorage.saveConfig(
      cfg.copyWith(activeAvatarTheme: themeName),
    );
    final r = cachedRootPath;
    if (r != null && themeName.isNotEmpty) {
      for (final k in moodKeys) {
        FileImage(File('$r/$themeName/$k.webp')).evict();
      }
    }
    themeVersion.value++;
  }

  static Future<void> deleteTheme(String themeName) async {
    final root = await init();
    final dir = Directory('$root/$themeName');
    if (dir.existsSync()) {
      await dir.delete(recursive: true);
    }
    final cfg = AiCompanionStorage.loadConfig();
    if (cfg.activeAvatarTheme == themeName) {
      await AiCompanionStorage.saveConfig(cfg.copyWith(activeAvatarTheme: ''));
    }
    final r = cachedRootPath;
    if (r != null && themeName.isNotEmpty) {
      for (final k in moodKeys) {
        FileImage(File('$r/$themeName/$k.webp')).evict();
      }
    }
    themeVersion.value++;
  }
}
