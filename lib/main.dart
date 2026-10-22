import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'services/task_repository.dart';
import 'services/user_profile_repository.dart';
import 'theme/app_theme.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(const MoodyDo());
}

class MoodyDo extends StatelessWidget {
  const MoodyDo({super.key, this.taskRepository, this.userProfileRepository});

  final TaskRepository? taskRepository;
  final UserProfileRepository? userProfileRepository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MoodyDo',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(fontFamily: GoogleFonts.outfit().fontFamily),
      darkTheme: AppTheme.dark(fontFamily: GoogleFonts.outfit().fontFamily),
      themeMode: ThemeMode.system,
      home: HomeScreen(
        taskRepository: taskRepository,
        userProfileRepository: userProfileRepository,
      ),
    );
  }
}
