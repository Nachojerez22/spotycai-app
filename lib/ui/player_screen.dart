import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../api/models.dart';
import '../player/player.dart';
import 'widgets/artwork.dart';
import 'widgets/cards.dart';

class PlayerScreen extends StatelessWidget {
  const PlayerScreen({super.key});

  static void open(BuildContext context) => Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const PlayerScreen()));

  @override
  Widget build(BuildContext context) {
    final ctl = PlayerController.instance;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.keyboard_arrow_down),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.queue_music),
            tooltip: 'Cola',
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const _QueueSheet(),
            ),
          ),
        ],
      ),
      body: StreamBuilder<Track?>(
        stream: ctl.currentStream,
        initialData: ctl.current,
        builder: (context, snap) {
          final t = snap.data;
          if (t == null) return const Center(child: Text('Nada en reproducción'));
          final text = Theme.of(context).textTheme;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                const Spacer(),
                AspectRatio(aspectRatio: 1, child: Artwork(t.artwork, radius: 12)),
                const Spacer(),
                Text(
                  t.name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(t.artistNames, style: text.bodyLarge?.copyWith(color: Colors.white70)),
                if (t.album != null)
                  Text(t.album!.name, style: text.bodyMedium?.copyWith(color: Colors.white54)),
                const SizedBox(height: 16),
                const _SeekBar(),
                const _Controls(),
                const Spacer(),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SeekBar extends StatefulWidget {
  const _SeekBar();

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final p = PlayerController.instance.player;
    return StreamBuilder<Duration>(
      stream: p.positionStream,
      builder: (context, snap) {
        final total = p.duration ?? Duration.zero;
        final pos = snap.data ?? Duration.zero;
        final max = total.inMilliseconds.toDouble();
        final value = (_drag ?? pos.inMilliseconds.toDouble()).clamp(0.0, max > 0 ? max : 1.0);
        return Column(
          children: [
            Slider(
              max: max > 0 ? max : 1,
              value: value,
              onChanged: max > 0 ? (v) => setState(() => _drag = v) : null,
              onChangeEnd: (v) {
                p.seek(Duration(milliseconds: v.round()));
                setState(() => _drag = null);
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(formatDuration(Duration(milliseconds: value.round()))),
                  Text(formatDuration(total)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls();

  @override
  Widget build(BuildContext context) {
    final p = PlayerController.instance.player;
    final primary = Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        StreamBuilder<bool>(
          stream: p.shuffleModeEnabledStream,
          builder: (_, s) => IconButton(
            icon: Icon(Icons.shuffle, color: s.data == true ? primary : null),
            onPressed: () async {
              final enable = !(s.data ?? false);
              if (enable) await p.shuffle();
              await p.setShuffleModeEnabled(enable);
            },
          ),
        ),
        IconButton(
          iconSize: 40,
          icon: const Icon(Icons.skip_previous),
          onPressed: () {
            if (p.position > const Duration(seconds: 3) || !p.hasPrevious) {
              p.seek(Duration.zero);
            } else {
              p.seekToPrevious();
            }
          },
        ),
        StreamBuilder<PlayerState>(
          stream: p.playerStateStream,
          builder: (_, s) {
            final st = s.data;
            final buffering =
                st?.processingState == ProcessingState.loading ||
                st?.processingState == ProcessingState.buffering;
            return IconButton.filled(
              iconSize: 48,
              icon: buffering
                  ? const SizedBox(
                      width: 48,
                      height: 48,
                      child: CircularProgressIndicator(color: Colors.black),
                    )
                  : Icon(st?.playing == true ? Icons.pause : Icons.play_arrow),
              onPressed: PlayerController.instance.togglePlay,
            );
          },
        ),
        IconButton(
          iconSize: 40,
          icon: const Icon(Icons.skip_next),
          onPressed: p.hasNext ? p.seekToNext : null,
        ),
        StreamBuilder<LoopMode>(
          stream: p.loopModeStream,
          builder: (_, s) {
            final mode = s.data ?? LoopMode.off;
            return IconButton(
              icon: Icon(
                mode == LoopMode.one ? Icons.repeat_one : Icons.repeat,
                color: mode == LoopMode.off ? null : primary,
              ),
              onPressed: () => p.setLoopMode(switch (mode) {
                LoopMode.off => LoopMode.all,
                LoopMode.all => LoopMode.one,
                LoopMode.one => LoopMode.off,
              }),
            );
          },
        ),
      ],
    );
  }
}

class _QueueSheet extends StatelessWidget {
  const _QueueSheet();

  @override
  Widget build(BuildContext context) {
    final ctl = PlayerController.instance;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (context, scroll) => StreamBuilder<int?>(
        stream: ctl.player.currentIndexStream,
        builder: (context, snap) => ListView.builder(
          controller: scroll,
          itemCount: ctl.queue.length,
          itemBuilder: (context, i) {
            final t = ctl.queue[i];
            final current = snap.data == i;
            return ListTile(
              leading: Artwork(t.artwork, size: 40),
              title: Text(
                t.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: current ? Theme.of(context).colorScheme.primary : null),
              ),
              subtitle: Text(t.artistNames, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => ctl.player.seek(Duration.zero, index: i),
            );
          },
        ),
      ),
    );
  }
}
