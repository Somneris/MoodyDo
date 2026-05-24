import 'package:flutter/material.dart';
import './taskbar/calendar_popup.dart';
import './taskbar/details_pill.dart';
import './taskbar/type_switch_button.dart';

class BottomTaskbar extends StatefulWidget {
  final ValueChanged<bool> onFocusChange;

  const BottomTaskbar({super.key, required this.onFocusChange});

  @override
  State<BottomTaskbar> createState() => _BottomTaskbarState();
}

class _BottomTaskbarState extends State<BottomTaskbar> {
  final FocusNode _focusNode = FocusNode();
  final TextEditingController _textController = TextEditingController();
  
  bool _hasText = false;
  String? _activeTab;
  String? _selectedDateTag;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      widget.onFocusChange(_focusNode.hasFocus);
    });

    _textController.addListener(() {
      final hasTextNow = _textController.text.isNotEmpty;
      if (_hasText != hasTextNow) {
        setState(() {
          _hasText = hasTextNow;
          if (!_hasText) {
            _activeTab = null;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20, 
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // --- 1. POPUP DE CALENDARIO ANIMADO ---
          AnimatedOpacity(
            duration: const Duration(milliseconds: 250),
            opacity: _activeTab == 'calendar' ? 1.0 : 0.0,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              offset: _activeTab == 'calendar' ? Offset.zero : const Offset(0, 0.5),
              child: IgnorePointer(
                ignoring: _activeTab != 'calendar',
                child: Builder(
                  builder: (context) {
                    // --- LÓGICA DE SEPARACIÓN DE DATA ---
                    String? initialDay;
                    String? initialTime;
                    if (_selectedDateTag != null) {
                      if (_selectedDateTag!.contains(',')) {
                        final parts = _selectedDateTag!.split(',');
                        initialDay = parts[0].trim();
                        initialTime = parts[1].trim();
                      } else {
                        initialDay = _selectedDateTag;
                      }
                    }

                    return CalendarPopup(
                      isOpen: _activeTab == 'calendar',
                      initialDay: initialDay,   // Le pasamos el día limpio
                      initialTime: initialTime, // Le pasamos la hora limpia
                      onCancel: () => setState(() => _activeTab = null),
                      onDaySelected: (day) => setState(() => _selectedDateTag = day),
                      onSave: (tag) {
                        setState(() {
                          _selectedDateTag = tag;
                          _activeTab = null; 
                        });
                      },
                    );
                  }
                ),
              ),
            ),
          ),

          // --- 2. PÍLDORA DE DETALLES (¡Animación de Cierre Arreglada!) ---
          AnimatedOpacity(
            duration: const Duration(milliseconds: 250),
            opacity: _hasText ? 1.0 : 0.0,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              // Si NO tiene texto, se desliza hacia abajo 0.5. Si tiene, a la posición cero.
              offset: _hasText ? Offset.zero : const Offset(0, 0.5),
              child: IgnorePointer(
                ignoring: !_hasText,
                child: DetailsPill(
                  selectedDateTag: _selectedDateTag,
                  activeTab: _activeTab,
                  onCalendarTap: () {
                    setState(() {
                      _activeTab = _activeTab == 'calendar' ? null : 'calendar';
                    });
                  },
                  onClearDate: () {
                    setState(() {
                      _selectedDateTag = null; // Borramos la fecha seleccionada
                      _activeTab = null;       // ¡Cerramos cualquier menú/popup que esté abierto!
                    });
                  },
                ),
              ),
            ),
          ),
          
          const SizedBox(height: 12),

          // --- 3. BARRA DE ENTRADA PRINCIPAL (Se mantiene) ---
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.grey.shade200, width: 1.5),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))
              ],
            ),
            child: Row(
              children: [
                TypeSwitchButton(onTypeChanged: (isEvent) {}),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _textController, 
                    focusNode: _focusNode,
                    decoration: InputDecoration(
                      hintText: 'Escribe un registro...',
                      hintStyle: TextStyle(color: Colors.grey.shade400),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(color: Colors.blue.shade50, shape: BoxShape.circle),
                  child: IconButton(
                    icon: const Icon(Icons.send_rounded, color: Colors.blue),
                    onPressed: () {
                      _focusNode.unfocus(); 
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}