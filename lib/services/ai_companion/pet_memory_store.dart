import 'dart:async';
import 'dart:convert';
import 'package:PiliPlus/utils/storage.dart';
import 'package:get/get.dart';

class PetMemoryItem {
  final String text, category;
  final int updatedAtMs;
  const PetMemoryItem({required this.text, this.category = 'habit', required this.updatedAtMs});
  Map<String, dynamic> toJson() => {'text': text, 'category': category, 'updatedAtMs': updatedAtMs};
  factory PetMemoryItem.fromJson(Map<String, dynamic> j) => PetMemoryItem(
    text: (j['text'] ?? '').toString(),
    category: (j['category'] ?? 'habit').toString(),
    updatedAtMs: (j['updatedAtMs'] as num? ?? 0).toInt(),
  );
}

abstract final class PetMemoryStore {
  static const _k = 'pili_ai_pet_memory_v1';
  static const maxItems = 40;
  static final RxList<PetMemoryItem> items = <PetMemoryItem>[].obs;
  static bool _loaded = false;
  static Timer? _saveTimer;

  static void ensureLoaded() {
    if (_loaded) return;
    _loaded = true;
    try {
      final raw = GStorage.setting.get(_k);
      if (raw is String && raw.isNotEmpty) {
        final list = jsonDecode(raw);
        if (list is List) {
          items.assignAll(list.whereType<Map>().map((e) => PetMemoryItem.fromJson(Map<String, dynamic>.from(e))).where((e) => e.text.trim().isNotEmpty));
        }
      }
    } catch (_) {}
  }

  static Future<void> _save() async {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 1500), () {
      _saveTimer = null;
      GStorage.setting.put(_k, jsonEncode(items.map((e) => e.toJson()).toList()));
    });
  }

  static Future<void> addFact(String text, {String category = 'habit'}) async {
    ensureLoaded();
    final c = text.trim();
    if (c.isEmpty) return;
    items.removeWhere((e) => e.text == c);
    if (category == 'up' && c.contains('（')) {
      final prefix = c.substring(0, c.indexOf('（') + 1);
      items.removeWhere((e) => e.category == 'up' && e.text.startsWith(prefix));
    }
    items.insert(0, PetMemoryItem(text: c, category: category, updatedAtMs: DateTime.now().millisecondsSinceEpoch));
    if (items.length > maxItems) items.removeRange(maxItems, items.length);
    await _save();
  }

  static Future<void> recordWatch({required String author, required String title, String? zone}) async {
    final a = author.trim(), t = title.trim();
    if (a.isNotEmpty) {
      await addFact('常看UP主/主播：$a（近期：《${t.length > 24 ? '${t.substring(0, 24)}…' : t}》）', category: 'up');
    }
    if (zone != null && zone.trim().isNotEmpty) await addFact('常逛分区：${zone.trim()}', category: 'zone');
  }

  static String? buildReturningGreeting({required String author, String? zone}) {
    ensureLoaded();
    final a = author.trim();
    if (a.isNotEmpty && items.any((e) => e.category == 'up' && e.text.contains(a))) {
      return '哟，又来看 $a 啦！我可还记得你上次看他呢~';
    }
    if (zone != null && zone.trim().isNotEmpty && items.any((e) => e.category == 'zone' && e.text.contains(zone.trim()))) {
      return '又逛回「${zone.trim()}」区啦，这期看起来很有意思！';
    }
    return null;
  }

  static Future<void> removeAt(int i) async { ensureLoaded(); if (i >= 0 && i < items.length) { items.removeAt(i); await _save(); } }
  static Future<void> clear() async { ensureLoaded(); items.clear(); await _save(); }
  static String buildMemorySummary() { ensureLoaded(); return items.take(15).map((e) => '- ${e.text}').join('\n'); }
}
