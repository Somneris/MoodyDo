import 'package:flutter/material.dart';

class ViewsMenu extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;

  const ViewsMenu({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
  });

  @override
  Widget build(BuildContext context) {
    // Medidas exactas para respetar tu diseño original
    const double buttonWidth = 64.0;
    const double buttonHeight = 44.0;
    const double spacing = 12.0;
    
    // Calculamos el ancho total para que el contenedor lo envuelva perfectamente
    const double totalWidth = (buttonWidth * 3) + (spacing * 2);

    return SizedBox(
      width: totalWidth,
      height: buttonHeight,
      child: Stack(
        children: [
          // --- 1. EL FONDO ANIMADO QUE VIAJA ---
          AnimatedPositioned(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOutCubic,
            top: 0,
            bottom: 0,
            // Multiplicamos el índice por el ancho del botón + su espacio
            left: selectedIndex * (buttonWidth + spacing),
            child: Container(
              width: buttonWidth,
              decoration: BoxDecoration(
                color: Colors.grey.shade200, 
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          
          // --- 2. LOS 3 BOTONES SEPARADOS ---
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildIconButton(icon: Icons.list_rounded, index: 0, width: buttonWidth),
              _buildIconButton(icon: Icons.home_rounded, index: 1, width: buttonWidth),
              _buildIconButton(icon: Icons.calendar_today_rounded, index: 2, width: buttonWidth),
            ],
          ),
        ],
      ),
    );
  }

  // --- DISEÑO DE CADA BOTÓN INDIVIDUAL ---
  Widget _buildIconButton({required IconData icon, required int index, required double width}) {
    final isSelected = selectedIndex == index;
    
    return GestureDetector(
      behavior: HitTestBehavior.opaque, 
      onTap: () => onItemSelected(index),
      child: Container(
        width: width, // Ancho fijo para mantener la forma
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          // El borde gris de siempre
          border: Border.all(
            color: Colors.grey.shade300, 
            width: 1.5,
          ),
        ),
        child: Center(
          child: Icon(
            icon,
            size: 22,
            color: isSelected ? Colors.black87 : Colors.black45,
          ),
        ),
      ),
    );
  }
}