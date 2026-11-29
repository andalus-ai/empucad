import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'presentation/design/app_theme.dart';
import 'presentation/screens/editor_screen.dart';
import 'presentation/state/theme_notifier.dart';

class EmpuCadApp extends ConsumerWidget {
  const EmpuCadApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
        title: 'EmpuCAD',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ref.watch(themeModeProvider),
        home: const EditorScreen(),
      );
}
