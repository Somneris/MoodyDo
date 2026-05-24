import 'package:flutter/material.dart';
import '../models/task_list_model.dart';

class ListsView extends StatelessWidget {
  final ScrollController scrollController;

  ListsView({super.key, required this.scrollController});

  final List<TaskListModel> defaultLists = [
    TaskListModel(id: '1', name: 'Importantes', emoji: '⭐', taskCount: 5, isDefault: true),
    TaskListModel(id: '2', name: 'Hoy', emoji: '📅', taskCount: 5, isDefault: true),
    TaskListModel(id: '3', name: 'Proximamente', emoji: '⏰', taskCount: 5, isDefault: true),
    TaskListModel(id: '4', name: 'Completadas', emoji: '✅', taskCount: 5, isDefault: true),
  ];

  final List<TaskListModel> userLists = [
    TaskListModel(id: '5', name: 'Lista', emoji: '☀️', taskCount: 0),
    TaskListModel(id: '6', name: 'Lista', emoji: '☀️', taskCount: 0),
    TaskListModel(id: '7', name: 'Lista', emoji: '☀️', taskCount: 0),
  ];

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      controller: scrollController,
      physics: const BouncingScrollPhysics(),
      slivers: [
        // --- SECCIÓN 1: Listas Default ---
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, // 2 columnas
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              mainAxisExtent: 56, // Altura fija de 56px para el estilo "píldora"
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) => _buildListCard(defaultLists[index]),
              childCount: defaultLists.length,
            ),
          ),
        ),

        const SliverToBoxAdapter(child: SizedBox(height: 24)),

        // --- SECCIÓN 2: Listas del Usuario + Botón Crear ---
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              mainAxisExtent: 56,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                // Si es el último elemento, mostramos el botón de "Crear Lista"
                if (index == userLists.length) {
                  return _buildCreateListButton();
                }
                return _buildListCard(userLists[index]);
              },
              // Sumamos 1 para hacerle espacio al botón de crear
              childCount: userLists.length + 1, 
            ),
          ),
        ),
      ],
    );
  }

  // Diseño idéntico a la foto de referencia
  Widget _buildListCard(TaskListModel listData) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade300, width: 1),
      ),
      child: Row(
        children: [
          Text(listData.emoji, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              listData.name,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: Colors.black87,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            listData.taskCount.toString(),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w400,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  // Botón especial para crear lista
  Widget _buildCreateListButton() {
    return InkWell(
      onTap: () {
        // Lógica futura para crear lista
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.transparent,
        ),
        child: const Row(
          children: [
            Icon(Icons.add, color: Colors.black54, size: 20),
            SizedBox(width: 8),
            Text(
              'Crear Lista',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }
}