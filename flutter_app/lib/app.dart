import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/home/presentation/home_screen.dart';

class RobotSampahApp extends StatelessWidget {
  const RobotSampahApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Robot Sampah Controller',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const HomeScreen(),
    );
  }
}
