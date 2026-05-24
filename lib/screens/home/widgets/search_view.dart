import 'package:flutter/material.dart';

class SearchView extends StatelessWidget {
  const SearchView({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('search_view'), // Clave vital para que Flutter la reconozca al hacer el fade
      color: Colors.white,
      width: double.infinity,
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Búsquedas recientes',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.history, color: Colors.grey),
            title: const Text('Revisar diseño en Figma', style: TextStyle(color: Colors.black54)),
            onTap: () {}, // Acción futura
          ),
          ListTile(
            leading: const Icon(Icons.history, color: Colors.grey),
            title: const Text('Comprar despensa', style: TextStyle(color: Colors.black54)),
            onTap: () {}, // Acción futura
          ),
        ],
      ),
    );
  }
}