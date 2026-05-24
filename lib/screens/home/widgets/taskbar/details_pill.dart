import 'package:flutter/material.dart';

class DetailsPill extends StatelessWidget {
  final VoidCallback onCalendarTap;
  final String? selectedDateTag;
  final VoidCallback onClearDate;
  final String? activeTab;

  const DetailsPill({
    super.key,
    required this.onCalendarTap,
    this.selectedDateTag,
    required this.onClearDate,
    this.activeTab,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200, width: 1.5),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 15, offset: const Offset(0, 5))
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildActionButton(
            icon: Icons.format_list_bulleted_rounded,
            isActive: activeTab == 'list',
            onTap: () => print("Lista")
          ),
          const SizedBox(width: 8),
          
          if (selectedDateTag != null)
            _buildDateTag()
          else
            _buildActionButton(
              icon: Icons.calendar_today_rounded,
              isActive: activeTab == 'calendar',
              onTap: onCalendarTap
            ),
            
          const SizedBox(width: 8),
          _buildActionButton(
            icon: Icons.flag_outlined,
            isActive: activeTab == 'flag',
            onTap: () => print("Tap bandera")
          ),
          const SizedBox(width: 8),
          _buildActionButton(
            icon: Icons.sentiment_satisfied_alt_rounded,
            isActive: activeTab == 'mood',
            onTap: () => print("Tap carita")
          ),
        ],
      ),
    );
  }

  Widget _buildDateTag() {
    return GestureDetector(
      onTap: onCalendarTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.blue.shade200),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              selectedDateTag!,
              style: TextStyle(color: Colors.blue.shade700, fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              onTap: onClearDate,
              child: Icon(Icons.close_rounded, size: 16, color: Colors.blue.shade700),
            )
          ],
        ),
      ),
    );
  }

  // --- ¡CAMBIO AQUÍ! Tonos suaves ---
  Widget _buildActionButton({required IconData icon, required bool isActive, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOutCubic,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          // Fondo celestito suave si está activo
          color: isActive ? Colors.blue.shade50 : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon, 
          // Ícono azul claro si está activo, gris si no
          color: isActive ? Colors.blue.shade700 : Colors.grey.shade600, 
          size: 24
        ),
      ),
    );
  }
}