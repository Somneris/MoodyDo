import 'package:flutter/material.dart';
import 'dart:math';

class TypeSwitchButton extends StatefulWidget {
  final ValueChanged<bool> onTypeChanged;

  const TypeSwitchButton({super.key, required this.onTypeChanged});

  @override
  State<TypeSwitchButton> createState() => _TypeSwitchButtonState();
}

class _TypeSwitchButtonState extends State<TypeSwitchButton> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  bool _isEvent = false;

  @override
  void initState() {
    super.initState();
    // Duración del giro de la píldora
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggleType() {
    if (_isEvent) {
      _controller.reverse();
    } else {
      _controller.forward();
    }
    _isEvent = !_isEvent;
    widget.onTypeChanged(_isEvent);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _toggleType,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          // Calculamos el ángulo de rotación de 0 a 180 grados (pi)
          final angle = _controller.value * pi;
          // Si pasó la mitad del giro, mostramos la parte trasera
          final isFrontVisible = angle <= pi / 2;

          return Transform(
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001) // Añade perspectiva 3D
              ..rotateX(angle), // Gira sobre el eje X (arriba/abajo)
            alignment: Alignment.center,
            child: isFrontVisible
                ? _buildSide('Tarea', Colors.blue.shade50, Colors.blue.shade700)
                : Transform(
                    // Enderezamos el texto trasero para que no se lea al revés
                    transform: Matrix4.identity()..rotateX(pi),
                    alignment: Alignment.center,
                    child: _buildSide('Evento', Colors.purple.shade50, Colors.purple.shade700),
                  ),
          );
        },
      ),
    );
  }

  Widget _buildSide(String text, Color bgColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 4),
          Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: textColor),
        ],
      ),
    );
  }
}