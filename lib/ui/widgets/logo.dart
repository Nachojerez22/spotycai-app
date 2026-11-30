import 'package:flutter/material.dart';

import '../theme.dart';

/// Antifaz de carnaval con un "play" en el ojo.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.height = 32});

  final double height;

  @override
  // PNG y no SVG: dibujar el SVG con degradados (flutter_svg) tumbaba el
  // emulador de Android de las pruebas.
  Widget build(BuildContext context) => Image.asset(
    'assets/images/logo_mark.png',
    height: height,
    filterQuality: FilterQuality.medium,
    semanticLabel: 'Spotycai',
  );
}

/// Logo completo: antifaz + "Spotycai" (+ lema opcional).
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 26, this.tagline = false, this.center = false});

  final double size;
  final bool tagline;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final word = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        LogoMark(height: size * 1.15),
        SizedBox(width: size * 0.3),
        ShaderMask(
          shaderCallback: (r) => const LinearGradient(colors: [kGoldLight, kGold]).createShader(r),
          child: Text(
            'Spotycai',
            style: TextStyle(fontFamily: kDisplayFont, fontSize: size, color: Colors.white, height: 1.25),
          ),
        ),
      ],
    );
    if (!tagline) return word;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        word,
        const SizedBox(height: 6),
        Text(
          'Las coplas del Carnaval de Cádiz',
          style: TextStyle(color: kCream.withValues(alpha: 0.75), fontSize: size * 0.5, letterSpacing: 0.4),
        ),
      ],
    );
  }
}
