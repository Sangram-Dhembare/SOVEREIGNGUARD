import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'router.dart';
import 'theme/tachi_theme.dart';

class SovereignGuardApp extends StatelessWidget {
  const SovereignGuardApp({super.key, this.allowRuntimeFontFetching = true});

  final bool allowRuntimeFontFetching;

  @override
  Widget build(BuildContext context) {
    GoogleFonts.config.allowRuntimeFetching = allowRuntimeFontFetching;
    return MaterialApp.router(
      title: 'SovereignGuard',
      debugShowCheckedModeBanner: false,
      theme: TachiTheme.build(),
      darkTheme: TachiTheme.build(),
      themeMode: ThemeMode.dark,
      routerConfig: appRouter,
    );
  }
}
