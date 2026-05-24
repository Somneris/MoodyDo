import 'package:flutter/material.dart';

class BottomInputBar extends StatefulWidget {
  final ValueChanged<bool> onFocusChange; // Nueva función para avisar al padre

  const BottomInputBar({super.key, required this.onFocusChange});

  @override
  State<BottomInputBar> createState() => _BottomInputBarState();
}

class _BottomInputBarState extends State<BottomInputBar> {
  final FocusNode _focusNode = FocusNode();
  bool _isEvent = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      setState(() {});
      // Le avisamos al HomeScreen que el estado de foco cambió
      widget.onFocusChange(_focusNode.hasFocus); 
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // ... Todo el código de tu diseño (Container, SafeArea, Row, etc) queda igual
    // (Usa el código que ya teníamos de la BottomInputBar)
    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_focusNode.hasFocus) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  IconButton(icon: const Icon(Icons.list), onPressed: () {}),
                  IconButton(icon: const Icon(Icons.calendar_today), onPressed: () {}),
                  IconButton(icon: const Icon(Icons.flag), onPressed: () {}),
                  IconButton(icon: const Icon(Icons.emoji_emotions), onPressed: () {}),
                ],
              ),
              const Divider(),
            ],
            Row(
              children: [
                IconButton(
                  icon: Icon(_isEvent ? Icons.event : Icons.check_circle_outline),
                  color: _isEvent ? Colors.blue : Colors.green,
                  onPressed: () {
                    setState(() { _isEvent = !_isEvent; });
                  },
                ),
                Expanded(
                  child: TextField(
                    focusNode: _focusNode,
                    decoration: const InputDecoration(
                      hintText: 'Agregar nueva tarea...',
                      border: InputBorder.none,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send, color: Colors.blue),
                  onPressed: () { _focusNode.unfocus(); },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}