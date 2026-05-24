import 'package:flutter/material.dart';

class HomeHeader extends StatelessWidget {
  final bool isSearching;
  final bool isInputFocused;
  final bool isScrolled; // <--- NUEVO
  final VoidCallback onSearchToggle;

  const HomeHeader({
    super.key,
    required this.isSearching,
    required this.isInputFocused,
    required this.isScrolled, // <--- NUEVO
    required this.onSearchToggle,
  });

  @override
  Widget build(BuildContext context) {
    final double searchBarWidth = MediaQuery.of(context).size.width * 0.60;

    return Padding(
      padding: const EdgeInsets.only(top: 16.0, left: 16.0, right: 16.0, bottom: 8.0),
      child: SizedBox(
        height: 56,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedOpacity(
              // Si buscamos, escribimos O Hacemos scroll, se oculta
              opacity: (isSearching || isInputFocused || isScrolled) ? 0.0 : 1.0, 
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOutCubic,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(fontSize: 14, color: Colors.grey),
                      children: [
                        TextSpan(
                          text: '🔅 Bienvenido, ', 
                          style: TextStyle(fontWeight: FontWeight.w100) 
                        ),
                        TextSpan(
                          text: 'Santiago', 
                          style: TextStyle(fontWeight: FontWeight.w200, color: Colors.black87) 
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Hay mucho por hacer', 
                    style: TextStyle(
                      fontSize: 20, 
                      fontWeight: FontWeight.bold, 
                      color: Colors.black87,
                      letterSpacing: -0.5,
                    )
                  ),
                ],
              ),
            ),

            AnimatedAlign(
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeInOutCubic,
              alignment: isSearching ? Alignment.center : Alignment.centerRight,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeInOutCubic,
                width: isSearching ? searchBarWidth : 0,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(50),
                ),
                // AQUÍ ESTÁ LA MAGIA PARA LA SALIDA SUAVE
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(50),
                  child: AnimatedOpacity(
                    // ¡CAMBIO AQUÍ! Misma duración para entrada y salida para que sea fluido
                    duration: const Duration(milliseconds: 300), 
                    curve: Curves.easeInOutCubic,
                    opacity: isSearching ? 1.0 : 0.0,
                    // Usamos SingleChildScrollView para que el TextField no se 
                    // "aplaste" mientras la barra se hace pequeña, simplemente se oculta
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const NeverScrollableScrollPhysics(),
                      child: SizedBox(
                        width: searchBarWidth, // Ancho fijo para evitar el aplastamiento
                        child: const TextField(
                          autofocus: true,
                          decoration: InputDecoration(
                            prefixIcon: Icon(Icons.search, color: Colors.black54, size: 20),
                            hintText: 'Buscar...',
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const CircleAvatar(
                  radius: 24,
                  backgroundImage: NetworkImage('https://via.placeholder.com/150'), 
                ),
                InkWell(
                  onTap: onSearchToggle,
                  borderRadius: BorderRadius.circular(24),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: isSearching ? Colors.grey[200] : Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isSearching ? Icons.close : Icons.search,
                      color: Colors.black87,
                      size: 24,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}