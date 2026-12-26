// "♩ = 96", com a figura desenhada: a fonte do aparelho nem sempre tem a
// mínima, e nenhuma tem a figura pontuada.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'andamento_mxl.dart';

class MarcaAndamento extends StatelessWidget {
  const MarcaAndamento({
    super.key,
    required this.batida,
    required this.valor,
    this.style,
  });

  final Batida batida;

  /// Batidas por minuto.
  final int valor;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final estilo = DefaultTextStyle.of(context).style.merge(style);
    final altura =
        MediaQuery.textScalerOf(context).scale(estilo.fontSize ?? 14) * 1.25;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          size: Size(altura * (batida.pontuada ? 0.75 : 0.6), altura),
          painter: _PintorFigura(batida, estilo.color ?? Colors.black),
        ),
        Text(' = $valor', style: estilo),
      ],
    );
  }
}

class _PintorFigura extends CustomPainter {
  const _PintorFigura(this.batida, this.cor);

  final Batida batida;
  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final cheia = Paint()..color = cor;
    final traco = Paint()
      ..color = cor
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * 0.07;
    final figura = batida.figura;
    final centro = Offset(h * 0.2, h * 0.83);
    final vazada = figura == Figura.semibreve || figura == Figura.minima;

    canvas.save();
    canvas.translate(centro.dx, centro.dy);
    canvas.rotate(-math.pi / 9);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: h * (vazada ? 0.33 : 0.38),
        height: h * (vazada ? 0.21 : 0.27),
      ),
      vazada ? traco : cheia,
    );
    canvas.restore();

    if (figura != Figura.semibreve) {
      final x = centro.dx + h * 0.165;
      canvas.drawLine(Offset(x, centro.dy), Offset(x, h * 0.05), traco);
      final bandeirolas = switch (figura) {
        Figura.colcheia => 1,
        Figura.semicolcheia => 2,
        _ => 0,
      };
      for (var i = 0; i < bandeirolas; i++) {
        final y = h * (0.05 + 0.2 * i);
        canvas.drawPath(
          Path()
            ..moveTo(x, y)
            ..quadraticBezierTo(
              x + h * 0.04,
              y + h * 0.16,
              x + h * 0.19,
              y + h * 0.24,
            )
            ..quadraticBezierTo(x + h * 0.1, y + h * 0.22, x, y + h * 0.18)
            ..close(),
          cheia,
        );
      }
    }
    if (batida.pontuada) {
      canvas.drawCircle(
        Offset(centro.dx + h * 0.4, centro.dy),
        h * 0.055,
        cheia,
      );
    }
  }

  @override
  bool shouldRepaint(_PintorFigura old) =>
      old.batida != batida || old.cor != cor;
}
