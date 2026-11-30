import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'logo.dart';

class Artwork extends StatelessWidget {
  const Artwork(this.url, {super.key, this.size, this.circle = false, this.radius = 6});

  final String? url;
  final double? size;
  final bool circle;
  final double radius;

  @override
  Widget build(BuildContext context) {
    // Sin carátula (o cargando): degradado de Carnaval con el antifaz.
    final placeholder = Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kNightElevated, Color(0xFF3A1A4F)],
        ),
      ),
      child: LayoutBuilder(
        builder: (_, box) {
          final side = box.biggest.shortestSide;
          final h = (side.isFinite ? side : 48) * 0.4;
          return Center(
            child: Opacity(opacity: 0.35, child: LogoMark(height: h)),
          );
        },
      ),
    );
    final image = url == null
        ? placeholder
        : CachedNetworkImage(
            imageUrl: url!,
            width: size,
            height: size,
            fit: BoxFit.cover,
            placeholder: (_, _) => placeholder,
            errorWidget: (_, _, _) => placeholder,
          );
    return circle
        ? ClipOval(child: image)
        : ClipRRect(borderRadius: BorderRadius.circular(radius), child: image);
  }
}
