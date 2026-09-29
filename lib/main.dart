import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(const MoodyDo());
}

class MoodyDo extends StatelessWidget {
  const MoodyDo({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MoodyDo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'SF Pro Display',
        scaffoldBackgroundColor: Colors.transparent,
      ),
      home: const HomeScreen(),
    );
  }
}
