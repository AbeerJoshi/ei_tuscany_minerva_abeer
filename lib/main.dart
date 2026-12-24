import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await windowManager.ensureInitialized();

  await Hive.initFlutter();
  await Hive.openBox('settings');   // user prefs, toggles, cached keys
  await Hive.openBox('api_cache');  // last successful API response per layer

  const options = WindowOptions(
    size: Size(1440, 900),
    minimumSize: Size(1024, 640),
    center: true,
    title: 'Tuscany — Entropy Intelligence',
    backgroundColor: Colors.transparent,
    titleBarStyle: TitleBarStyle.normal,
  );

  await windowManager.waitUntilReadyToShow(options, () async {
    await windowManager.show();
    await windowManager.focus();
  });

  runApp(const ProviderScope(child: TuscanyApp()));
}