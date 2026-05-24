import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';

class CalendarPopup extends StatefulWidget {
  final bool isOpen;
  final String? initialDay;   // NUEVO: Para saber si ya había un día elegido
  final String? initialTime;  // NUEVO: Para saber si ya había una hora elegida
  final ValueChanged<String> onDaySelected;
  final ValueChanged<String> onSave;
  final VoidCallback onCancel;

  const CalendarPopup({
    super.key,
    required this.isOpen,
    this.initialDay,
    this.initialTime,
    required this.onDaySelected,
    required this.onSave,
    required this.onCancel,
  });

  @override
  State<CalendarPopup> createState() => _CalendarPopupState();
}

class _CalendarPopupState extends State<CalendarPopup> {
  int _step = 0; // 0: Día | 1: Pregunta Hora | 2: Rueda | 3: Resumen de Edición
  String? _selectedDay;
  DateTime _selectedTime = DateTime.now();
  bool _hasTime = false;

  @override
  void didUpdateWidget(CalendarPopup oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Al abrirse, evaluamos si ya existe una selección previa
    if (widget.isOpen && !oldWidget.isOpen) {
      if (widget.initialDay != null) {
        setState(() {
          _selectedDay = widget.initialDay;
          _hasTime = widget.initialTime != null;
          if (_hasTime) {
            // Intentamos parsear la hora previa si existe (ej: "14:30")
            try {
              final parts = widget.initialTime!.split(':');
              final now = DateTime.now();
              _selectedTime = DateTime(now.year, now.month, now.day, int.parse(parts[0]), int.parse(parts[1]));
            } catch (_) {
              _selectedTime = DateTime.now();
            }
          }
          _step = 3; // ¡Ir directo a la pantalla de Resumen!
        });
      } else {
        setState(() {
          _step = 0;
          _selectedDay = null;
          _hasTime = false;
        });
      }
    }
  }

  // --- PASO 0: Seleccionar Día ---
  Widget _buildDaySelector() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildDayOption('Elegir'),
        const SizedBox(width: 8),
        _buildDayOption('Otra semana'),
        const SizedBox(width: 8),
        _buildDayOption('Mañana'),
        const SizedBox(width: 8),
        _buildDayOption('Hoy'),
      ],
    );
  }

  Widget _buildDayOption(String text) {
    // Si estamos re-seleccionando el día, marcamos en azul clarito el que ya estaba seleccionado
    final isSelected = text == _selectedDay;
    return _buildRectButton(
      text: text,
      color: isSelected ? Colors.blue.shade50 : Colors.grey.shade200,
      textColor: isSelected ? Colors.blue.shade700 : Colors.black87,
      onTap: () {
        setState(() {
          _selectedDay = text;
          // Si ya tenía una hora asignada previamente en el resumen, vuelve al resumen. Si no, pregunta por hora.
          _step = _hasTime ? 3 : 1; 
        });
        _notificarCambio();
      },
    );
  }

  // --- PASO 1: Preguntar si quiere hora ---
  Widget _buildHourChoice() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildRectButton(
          text: "Sin Hora",
          color: Colors.grey.shade200,
          textColor: Colors.black87,
          onTap: () {
            setState(() {
              _hasTime = false;
            });
            widget.onSave(_selectedDay!); 
          },
        ),
        const SizedBox(width: 8),
        _buildRectButton(
          text: "Elegir Hora",
          color: Colors.blue.shade50,
          textColor: Colors.blue.shade700,
          onTap: () => setState(() => _step = 2),
        ),
      ],
    );
  }

  // --- PASO 2: Rueda de Selección de Hora ---
  Widget _buildTimePicker() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 130, 
          width: 160, 
          child: CupertinoDatePicker(
            mode: CupertinoDatePickerMode.time,
            initialDateTime: _selectedTime,
            backgroundColor: Colors.transparent, 
            onDateTimeChanged: (DateTime newTime) {
              _selectedTime = newTime;
            },
          ),
        ),
        const SizedBox(width: 16),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () {
                // Cancelar modificación de hora: regresamos al paso anterior (Resumen si venía de ahí, o Paso 1)
                setState(() => _step = _selectedDay != null && widget.initialDay != null ? 3 : 1);
              },
              borderRadius: BorderRadius.circular(20),
              child: const Padding(
                padding: EdgeInsets.all(8.0),
                child: Icon(Icons.close_rounded, color: Colors.grey, size: 28),
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: () {
                setState(() {
                  _hasTime = true;
                });
                _notificarCambio();
                // Al confirmar la hora, guardamos definitivamente todo el conjunto
                final timeStr = "${_selectedTime.hour}:${_selectedTime.minute.toString().padLeft(2, '0')}";
                widget.onSave("$_selectedDay, $timeStr");
              },
              borderRadius: BorderRadius.circular(20),
              child: const Padding(
                padding: EdgeInsets.all(8.0),
                child: Icon(Icons.check_circle_rounded, color: Colors.green, size: 28),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // --- PASO 3: NUEVA PANTALLA DE RESUMEN (¡Con la X para borrar hora!) ---
  Widget _buildSummaryView() {
    final timeStr = "${_selectedTime.hour}:${_selectedTime.minute.toString().padLeft(2, '0')}";
    
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Bloque 1: El Día seleccionado (Al tocarlo, permite cambiar el día)
        _buildRectButton(
          text: _selectedDay ?? '',
          color: Colors.blue.shade50,
          textColor: Colors.blue.shade700,
          onTap: () => setState(() => _step = 0),
        ),
        const SizedBox(width: 8),
        
        // Bloque 2: La Hora (¡Ahora con botón X integrado!)
        if (_hasTime)
          Container(
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Zona táctil para editar la hora
                InkWell(
                  onTap: () => setState(() => _step = 2),
                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(10)),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12, right: 6, top: 10, bottom: 10),
                    child: Text(
                      timeStr, 
                      style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w600, fontSize: 14)
                    ),
                  ),
                ),
                // Zona táctil para BORRAR la hora
                InkWell(
                  onTap: () {
                    setState(() {
                      _hasTime = false; // Quitamos la hora
                    });
                    _notificarCambio(); // Reflejamos el cambio arriba al instante
                  },
                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(10)),
                  child: const Padding(
                    padding: EdgeInsets.only(left: 4, right: 10, top: 10, bottom: 10),
                    child: Icon(Icons.close_rounded, size: 18, color: Colors.grey),
                  ),
                ),
              ],
            ),
          )
        else
          // Si no tiene hora, mostramos el botón normal de poner hora
          _buildRectButton(
            text: "Poner Hora",
            color: Colors.grey.shade100,
            textColor: Colors.black54,
            onTap: () => setState(() => _step = 2), 
          ),
          
        const SizedBox(width: 12),
        // Botón de confirmación final del resumen
        InkWell(
          onTap: () {
            if (_hasTime) {
              widget.onSave("$_selectedDay, $timeStr");
            } else {
              widget.onSave(_selectedDay!);
            }
          },
          borderRadius: BorderRadius.circular(20),
          child: const Padding(
            padding: EdgeInsets.all(4.0),
            child: Icon(Icons.check_circle_rounded, color: Colors.green, size: 28),
          ),
        ),
      ],
    );
  }

  // Helper para avisar a la details_pill que refresque su texto de inmediato
  void _notificarCambio() {
    if (_hasTime) {
      final timeStr = "${_selectedTime.hour}:${_selectedTime.minute.toString().padLeft(2, '0')}";
      widget.onDaySelected("$_selectedDay, $timeStr");
    } else {
      widget.onDaySelected(_selectedDay!);
    }
  }

  Widget _buildRectButton({required String text, required Color color, required Color textColor, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          text,
          style: TextStyle(color: textColor, fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200, width: 1.5),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 5))
        ],
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Builder(
            builder: (context) {
              if (_step == 0) return _buildDaySelector();
              if (_step == 1) return _buildHourChoice();
              if (_step == 2) return _buildTimePicker();
              return _buildSummaryView();
            },
          ),
        ),
      ),
    );
  }
}