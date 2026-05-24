import 'package:flutter/material.dart';
import 'widgets/home_header.dart';
import 'widgets/views_menu.dart';
import 'widgets/bottom_taskbar.dart';
import 'widgets/search_view.dart';
import 'package:moodydo/views/lists_view.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isSearching = false;
  bool _isInputFocused = false;
  bool _isScrolled = false;
  int _currentViewIndex = 0; // Índice de la vista actual (0: Listas, 1: Home, 2: Calendario)
  
  late ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(() {
      if (_scrollController.offset > 20 && !_isScrolled) {
        setState(() => _isScrolled = true);
      } else if (_scrollController.offset <= 20 && _isScrolled) {
        setState(() => _isScrolled = false);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // Esta función decide qué vista pintar según el menú
  Widget _buildCurrentView() {
    switch (_currentViewIndex) {
      case 0:
        return ListsView(scrollController: _scrollController);
      case 1:
      case 2:
      default:
        // Mensaje temporal para las otras vistas
        return Center(
          child: Text(
            'Vista en construcción 🚧',
            style: TextStyle(color: Colors.grey.shade400, fontSize: 16),
          ),
        );
    }
  }
@override
  Widget build(BuildContext context) {
    final bool shouldCollapse = _isInputFocused || _isScrolled;
    
    final double topSpacingNormal = 90.0; 
    final double topSpacingCollapsed = topSpacingNormal - 70.0; 

    return Scaffold(
      backgroundColor: Colors.white,
      // ¡TRUCO ESTÉTICO! Evita que Flutter aplaste todo cuando sale el teclado.
      // La barra flotante se encargará de subir sola gracias al MediaQuery que le pusimos.
      resizeToAvoidBottomInset: false, 
      
      // ELIMINAMOS la línea de "bottomNavigationBar" que estaba al final, 
      // y metemos la barra al Stack de la siguiente manera:
      body: SafeArea(
        child: Stack(
          children: [
            // --- 1. EL CONTENIDO INFERIOR (Cambia entre Búsqueda y Home) ---
            Positioned.fill(
              // ... (Todo el AnimatedSwitcher de las listas y la búsqueda que ya teníamos queda igual)
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: _isSearching
                    ? const Padding(
                        padding: EdgeInsets.only(top: 80.0), 
                        child: SearchView(),
                      )
                    : Stack(
                        key: const ValueKey('home_views'),
                        children: [
                          AnimatedPositioned(
                            duration: const Duration(milliseconds: 350),
                            curve: Curves.easeInOutCubic,
                            top: shouldCollapse ? topSpacingCollapsed : topSpacingNormal,
                            left: 0, right: 0, bottom: 0,
                            child: Column(
                              children: [
                                ViewsMenu(
                                  selectedIndex: _currentViewIndex,
                                  onItemSelected: (index) {
                                    setState(() {
                                      _currentViewIndex = index;
                                      _isScrolled = false; 
                                    });
                                  },
                                ),
                                Expanded(
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 300),
                                    child: _buildCurrentView(), // Aquí van tus listas
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
            ),

            // --- 2. EL HEADER (Siempre visible arriba de todo) ---
            Positioned(
              top: 0, left: 0, right: 0,
              child: HomeHeader(
                isSearching: _isSearching,
                isInputFocused: _isInputFocused,
                isScrolled: _isScrolled,
                onSearchToggle: () => setState(() => _isSearching = !_isSearching),
              ),
            ),

            // --- 3. NUESTRA NUEVA BARRA FLOTANTE ---
            // Solo la mostramos si NO estamos en la vista de búsqueda
            if (!_isSearching)
              Align(
                alignment: Alignment.bottomCenter,
                child: BottomTaskbar(
                  onFocusChange: (hasFocus) {
                    setState(() {
                      _isInputFocused = hasFocus;
                    });
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}