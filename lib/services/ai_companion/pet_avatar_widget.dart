import 'package:material_ui/material_ui.dart';

enum PetMood {
  idle('idle'),
  laugh('laugh'),
  shock('shock'),
  smug('smug'),
  drag('drag'),
  peek('peek');

  final String key;
  const PetMood(this.key);

  String get assetPath => 'assets/images/ai_avatar/$key.webp';

  static PetMood fromString(String? value) {
    final v = (value ?? '').trim().toLowerCase();
    return switch (v) {
      'laugh' => PetMood.laugh,
      'shock' => PetMood.shock,
      'smug' => PetMood.smug,
      'drag' => PetMood.drag,
      'peek' => PetMood.peek,
      _ => PetMood.idle,
    };
  }
}

class PetAvatarWidget extends StatefulWidget {
  final PetMood mood;
  final double size;
  final bool lowPower;
  final bool freezeAnimation;
  final bool flipX;

  const PetAvatarWidget({
    super.key,
    required this.mood,
    this.size = 92,
    this.lowPower = false,
    this.freezeAnimation = false,
    this.flipX = false,
  });

  @override
  State<PetAvatarWidget> createState() => _PetAvatarWidgetState();
}

class _PetAvatarWidgetState extends State<PetAvatarWidget> {
  bool _precached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      for (final mood in PetMood.values) {
        precacheImage(
          ResizeImage(
            AssetImage(mood.assetPath),
            width: 200,
            height: 200,
          ),
          context,
        ).catchError((_) {});
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: RepaintBoundary(
        child: TickerMode(
          enabled: !widget.freezeAnimation,
          child: Transform.flip(
            flipX: widget.flipX,
            child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 100),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            child: Image.asset(
              widget.mood.assetPath,
              key: ValueKey<PetMood>(widget.mood),
              width: widget.size,
              height: widget.size,
              cacheWidth: 200,
              cacheHeight: 200,
              gaplessPlayback: true,
              fit: BoxFit.contain,
              filterQuality: widget.lowPower
                  ? FilterQuality.low
                  : FilterQuality.medium,
              errorBuilder: (_, _, _) => Container(
                width: widget.size * 0.56,
                height: widget.size * 0.56,
                decoration: BoxDecoration(
                  color: const Color(0xCC1B1F2A),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0x66FFFFFF),
                    width: 1.2,
                  ),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }
}
