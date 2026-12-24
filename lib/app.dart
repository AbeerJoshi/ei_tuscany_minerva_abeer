import 'package:flutter/material.dart';

import 'core/app_theme.dart';
import 'features/map/map_screen.dart';

class TuscanyApp extends StatelessWidget {
  const TuscanyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tuscany — Entropy Intelligence',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: const MapScreen(),
    );
  }
}