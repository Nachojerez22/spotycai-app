import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../api/models.dart';
import '../player/player.dart';
import 'actions.dart';
import 'widgets/artwork.dart';
import 'theme.dart';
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
    return StreamBuilder<Track?>(
      stream: ctl.currentStream,
      initialData: ctl.current,
      builder: (context, snap) {
        final t = snap.data;
        return DecoratedBox(
          // Fondo: de rojo Falla a noche de Carnaval, con confeti.
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [kFallaDark, Color(0xFF3A1A4F), kNight],
              stops: [0, 0.45, 1],
            ),
          ),
          child: Stack(
            children: [
              const Positioned.fill(child: CustomPaint(painter: ConfettiPainter(seed: 3, opacity: 0.25))),
              Scaffold(
                backgroundColor: Colors.transparent,
                appBar: AppBar(
                  backgroundColor: Colors.transparent,
                  leading: IconButton(
                    icon: const Icon(Icons.keyboard_arrow_down),
                    onPressed: () => Navigator.pop(context),
                  ),
                  actions: [
                    const _SleepTimerButton(),
                    if (t != null)
                      IconButton(
                        icon: const Icon(Icons.more_vert),
                        onPressed: () => showTrackMenu(context, t),
                      ),
                  ],
                ),
                body: t == null
                    ? const Center(child: Text('Nada en reproducción'))
                    : SafeArea(child: _Body(track: t)),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    final t = track;
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, box) {
        final art = (box.maxWidth - 48).clamp(120.0, box.maxHeight * 0.45);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const Spacer(),
              Artwork(t.artwork, size: art, radius: 12),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [t.artistNames, if (t.album != null) t.album!.name].join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyMedium?.copyWith(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  LikeButton(type: 'track', id: t.id, size: 28),
                ],
              ),
              const SizedBox(height: 8),
              const _SeekBar(),
              const _Controls(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(icon: const Icon(Icons.share), onPressed: () => share(t.name, t.webUrl)),
                  IconButton(
                    icon: const Icon(Icons.queue_music),
                    tooltip: 'Cola',
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      showDragHandle: true,
                      builder: (_) => const _QueueSheet(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }
}

class _SleepTimerButton extends StatelessWidget {
  const _SleepTimerButton();

  @override
  Widget build(BuildContext context) {
    final ctl = PlayerController.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([ctl.sleepAt, ctl.sleepAtEndOfTrack]),
      builder: (context, _) {
        final active = ctl.sleepAt.value != null || ctl.sleepAtEndOfTrack.value;
        return IconButton(
          tooltip: 'Temporizador',
          icon: Icon(Icons.bedtime_outlined, color: active ? Theme.of(context).colorScheme.primary : null),
          onPressed: () => _choose(context),
        );
      },
    );
  }

  Future<void> _choose(BuildContext context) async {
    final ctl = PlayerController.instance;
    final at = ctl.sleepAt.value;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) {
        Widget option(String label, VoidCallback onTap) => ListTile(
          title: Text(label),
          onTap: () {
            onTap();
            Navigator.pop(sheet);
          },
        );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('Parar la música dentro de…'),
                subtitle: at != null
                    ? Text('Se parará a las ${TimeOfDay.fromDateTime(at).format(context)}')
                    : ctl.sleepAtEndOfTrack.value
                    ? const Text('Se parará al acabar esta pista')
                    : null,
              ),
              for (final m in [15, 30, 45, 60, 90])
                option('$m minutos', () => ctl.setSleepTimer(Duration(minutes: m))),
              option('Al acabar esta pista', ctl.sleepAtEndOfCurrentTrack),
              if (at != null || ctl.sleepAtEndOfTrack.value)
                option('Desactivar temporizador', () => ctl.setSleepTimer(null)),
            ],
          ),
        );
      },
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
    final ctl = PlayerController.instance;
    final p = ctl.player;
    final primary = Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        StreamBuilder<bool>(
          stream: p.shuffleModeEnabledStream,
          builder: (_, s) => IconButton(
            icon: Icon(Icons.shuffle, color: s.data == true ? primary : null),
            onPressed: () => ctl.setShuffle(!(s.data ?? false)),
          ),
        ),
        IconButton(iconSize: 40, icon: const Icon(Icons.skip_previous), onPressed: ctl.previous),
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
                      child: Padding(
                        padding: EdgeInsets.all(8),
                        child: CircularProgressIndicator(color: Colors.black),
                      ),
                    )
                  : Icon(st?.playing == true ? Icons.pause : Icons.play_arrow),
              onPressed: ctl.togglePlay,
            );
          },
        ),
        StreamBuilder<SequenceState?>(
          stream: p.sequenceStateStream,
          builder: (_, _) => IconButton(
            iconSize: 40,
            icon: const Icon(Icons.skip_next),
            onPressed: (ctl.currentIndex ?? 0) < ctl.queue.length - 1 || p.loopMode == LoopMode.all
                ? ctl.next
                : null,
          ),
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
      builder: (context, scroll) => StreamBuilder<SequenceState?>(
        stream: ctl.player.sequenceStateStream,
        builder: (context, snap) {
          final current = ctl.currentIndex;
          final queue = ctl.queue;
          return ListView.builder(
            controller: scroll,
            itemCount: queue.length,
            itemBuilder: (context, i) {
              final t = queue[i];
              final isCurrent = current == i;
              return ListTile(
                leading: Artwork(t.artwork, size: 40),
                title: Text(
                  t.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: isCurrent ? Theme.of(context).colorScheme.primary : null),
                ),
                subtitle: Text(t.artistNames, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: isCurrent
                    ? const Icon(Icons.graphic_eq)
                    : IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Quitar de la cola',
                        onPressed: () => ctl.removeFromQueue(i),
                      ),
                onTap: () => ctl.skipTo(i),
              );
            },
          );
        },
      ),
    );
  }
}
