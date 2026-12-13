import sys

path = sys.argv[1]
s = open(path, encoding="utf-8").read()
if "_emoteRasterCache" in s and "_textRasterCache" in s:
    print("canvas_danmaku already patched:", path)
    sys.exit(0)
if "static final Paint _emotePaint" not in s:
    print("canvas_danmaku legacy version skipped:", path)
    sys.exit(0)
    
def rep(text, old, new, tag):
    assert text.count(old) == 1, f"{tag}: count={text.count(old)}"
    return text.replace(old, new, 1)

if "_emoteRasterCache" not in s:
    s = rep(
        s,
        "  static final Paint _emotePaint = Paint()\n    ..filterQuality = FilterQuality.medium;\n",
        "  static final Paint _emotePaint = Paint()\n    ..filterQuality = FilterQuality.medium;\n\n"
        "  static final Map<(ui.Image, double, double, double), (ui.Image, double, double)> _emoteRasterCache = {};\n"
        "  static final Map<String, RegExp> _emoteRegExpCache = {};\n"
        "  static final Map<(String, int, int?, double, int, double, double, bool), ui.Image> _textRasterCache = {};\n",
        "cd_caches"
    )
    s = rep(
        s,
        "    final emote = content.emoteImage!;\n    final targetH = fontSize * 1.85;",
        "    final emote = content.emoteImage!;\n"
        "    final cacheKey = !content.selfSend ? (emote, fontSize, strokeWidth, devicePixelRatio) : null;\n"
        "    if (cacheKey != null) {\n"
        "      final cached = _emoteRasterCache[cacheKey];\n"
        "      if (cached != null) {\n"
        "        return (cached.$1.clone(), cached.$2, cached.$3);\n"
        "      }\n"
        "    }\n"
        "    final targetH = fontSize * 1.85;",
        "cd_emote_hit"
    )
    s = rep(
        s,
        "    pic.dispose();\n    return (img, w, h);\n  }\n\n  static (ui.Image, double, double) recordMixedDanmakuImage({",
        "    pic.dispose();\n"
        "    if (cacheKey != null) {\n"
        "      if (_emoteRasterCache.length >= 128) {\n"
        "        final oldestKey = _emoteRasterCache.keys.first;\n"
        "        _emoteRasterCache.remove(oldestKey)?.$1.dispose();\n"
        "      }\n"
        "      _emoteRasterCache[cacheKey] = (img.clone(), w, h);\n"
        "    }\n"
        "    return (img, w, h);\n  }\n\n  static (ui.Image, double, double) recordMixedDanmakuImage({",
        "cd_emote_store"
    )
    s = rep(
        s,
        "    final regExp = RegExp(emotes.keys.map(RegExp.escape).join('|'));",
        "    final regKey = emotes.keys.join('\\u0000');\n"
        "    final regExp = _emoteRegExpCache[regKey] ??= () {\n"
        "      if (_emoteRegExpCache.length >= 64) {\n"
        "        _emoteRegExpCache.remove(_emoteRegExpCache.keys.first);\n"
        "      }\n"
        "      return RegExp(emotes.keys.map(RegExp.escape).join('|'));\n"
        "    }();",
        "cd_regexp"
    )

if "_textRasterCache" not in s:
    s = rep(
        s,
        "  static final Map<String, RegExp> _emoteRegExpCache = {};\n",
        "  static final Map<String, RegExp> _emoteRegExpCache = {};\n"
        "  static final Map<(String, int, int?, double, int, double, double, bool), ui.Image> _textRasterCache = {};\n",
        "cd_text_cache_decl"
    )

if "final textCacheKey =" not in s:
    s = rep(
        s,
        "  static ui.Image recordDanmakuImage({\n"
        "    required ui.Paragraph contentParagraph,\n"
        "    required DanmakuContentItem content,\n"
        "    required double fontSize,\n"
        "    required int fontWeight,\n"
        "    required double strokeWidth,\n"
        "  }) {\n"
        "    double w = contentParagraph.maxIntrinsicWidth + strokeWidth;",
        "  static ui.Image recordDanmakuImage({\n"
        "    required ui.Paragraph contentParagraph,\n"
        "    required DanmakuContentItem content,\n"
        "    required double fontSize,\n"
        "    required int fontWeight,\n"
        "    required double strokeWidth,\n"
        "  }) {\n"
        "    final textCacheKey = (!content.selfSend && content.text.length <= 24)\n"
        "        ? (content.text, content.color.toARGB32(), content.count, fontSize, fontWeight, strokeWidth, devicePixelRatio, content.isColorful)\n"
        "        : null;\n"
        "    if (textCacheKey != null) {\n"
        "      final cached = _textRasterCache[textCacheKey];\n"
        "      if (cached != null) return cached.clone();\n"
        "    }\n"
        "    double w = contentParagraph.maxIntrinsicWidth + strokeWidth;",
        "cd_text_hit"
    )
    s = rep(
        s,
        "    final img = pic.toImageSync(\n"
        "      (w * devicePixelRatio).ceil(),\n"
        "      (h * devicePixelRatio).ceil(),\n"
        "    );\n"
        "    pic.dispose();\n"
        "    return img;\n"
        "  }",
        "    final img = pic.toImageSync(\n"
        "      (w * devicePixelRatio).ceil(),\n"
        "      (h * devicePixelRatio).ceil(),\n"
        "    );\n"
        "    pic.dispose();\n"
        "    if (textCacheKey != null) {\n"
        "      if (_textRasterCache.length >= 256) {\n"
        "        final oldestKey = _textRasterCache.keys.first;\n"
        "        _textRasterCache.remove(oldestKey)?.dispose();\n"
        "      }\n"
        "      _textRasterCache[textCacheKey] = img.clone();\n"
        "    }\n"
        "    return img;\n"
        "  }",
        "cd_text_store"
    )

open(path, "w", encoding="utf-8").write(s)
print("Patched canvas_danmaku successfully:", path)
