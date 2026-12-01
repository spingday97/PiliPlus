import 'dart:async';

import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/services/live_media3_player.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

class PlayOrPauseButton extends StatefulWidget {
  final PlPlayerController plPlayerController;

  const PlayOrPauseButton({
    super.key,
    required this.plPlayerController,
  });

  @override
  PlayOrPauseButtonState createState() => PlayOrPauseButtonState();
}

class PlayOrPauseButtonState extends State<PlayOrPauseButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;
  StreamSubscription<bool>? subscription;
  Player? player;

  bool get _isPlaying =>
      player?.state.playing ?? LiveMedia3Player.instance.isPlaying.value;

  @override
  void initState() {
    super.initState();
    player = widget.plPlayerController.videoPlayerController;
    controller = AnimationController(
      vsync: this,
      value: _isPlaying ? 1 : 0,
      duration: const Duration(milliseconds: 200),
    );
    if (player != null) {
      subscription = player!.stream.playing.listen(_onPlayingChanged);
    } else {
      subscription =
          LiveMedia3Player.instance.isPlaying.listen(_onPlayingChanged);
    }
  }

  void _onPlayingChanged(bool playing) {
    if (playing) {
      controller.forward();
    } else {
      controller.reverse();
    }
  }

  @override
  void dispose() {
    subscription?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 42,
      height: 34,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.plPlayerController.onDoubleTapCenter,
        child: Center(
          child: AnimatedIcon(
            semanticLabel: _isPlaying ? '暂停' : '播放',
            progress: controller,
            icon: AnimatedIcons.play_pause,
            color: Colors.white,
            size: 20,
          ),
        ),
      ),
    );
  }
}
