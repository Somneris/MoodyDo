import 'package:flutter/material.dart';
import './screens/home/home_screen.dart'; // Importamos tu nueva pantalla

void main() {
  runApp(const MoodyDoApp());
}

class MoodyDoApp extends StatelessWidget {
  const MoodyDoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MoodyDo',
      debugShowCheckedModeBanner: false, // Quita la etiqueta fea de "DEBUG"
      theme: ThemeData(
        // Aquí luego pondremos tu tipografía y colores de Figma
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.black),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5F5F5), // Un gris muy claro para el fondo
      ),
      home: const HomeScreen(), // Le decimos que arranque en tu Home
    );
  }
}