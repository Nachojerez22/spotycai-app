import 'package:flutter/material.dart';

import '../api/models.dart';
import '../player/player.dart';
import 'player_screen.dart';
import 'theme.dart';
import 'widgets/artwork.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final ctl = PlayerController.instance;
    return StreamBuilder<Track?>(
      stream: ctl.currentStream,
      initialData: ctl.current,
      builder: (context, snap) {
        final t = snap.data;
        if (t == null) return const SizedBox.shrink();
        return Material(
          color: kNightElevated,
          shape: const Border(top: BorderSide(color: Color(0x55F2B33D))),
          child: InkWell(
            onTap: () => PlayerScreen.open(context),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                StreamBuilder<Duration>(
                  stream: ctl.player.positionStream,
                  builder: (_, s) {
                    final total = ctl.player.duration?.inMilliseconds ?? 0;
                    final pos = s.data?.inMilliseconds ?? 0;
                    return LinearProgressIndicator(value: total > 0 ? pos / total : 0, minHeight: 2);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
                  child: Row(
                    children: [
                      Artwork(t.artwork, size: 44, radius: 4),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              t.artistNames,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white60, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      StreamBuilder<bool>(
                        stream: ctl.player.playingStream,
                        builder: (_, s) => IconButton(
                          icon: Icon(s.data == true ? Icons.pause : Icons.play_arrow),
                          onPressed: ctl.togglePlay,
                        ),
                      ),
                      IconButton(icon: const Icon(Icons.skip_next), onPressed: ctl.next),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
