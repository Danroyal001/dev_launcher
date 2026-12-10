import 'package:material_ui/material_ui.dart';

import 'components/theme.dart';
import 'dartvel_client/dartvel_client.dart';

/// The launcher is dark on every phone: a home screen sits behind every other
/// app, and a white flash between them is the one thing it must not do.
@DVAppRoot()
Widget _launcherRoot(BuildContext context, DVAppParts parts) => MaterialApp.router(
      title: 'Dev Launcher',
      debugShowCheckedModeBanner: false,
      themeMode: .dark,
      darkTheme: launcherTheme(),
      theme: launcherTheme(),
      routerConfig: parts.router,
    );

/// Dartvel's default theme in the launcher's dark palette and face, so fields,
/// the cursor, selection and scrollbars match.
ThemeData launcherTheme() {
  final ThemeData base = dartvelDefaultTheme(.dark);
  return base.copyWith(
    // Transparent, so the phone's wallpaper shows behind every screen.
    scaffoldBackgroundColor: const Color(0x00000000),
    canvasColor: const Color(0x00000000),
    colorScheme: base.colorScheme.copyWith(primary: WallpaperColors.accent, surface: WallpaperColors.surface, onSurface: WallpaperColors.text),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: WallpaperColors.accent, selectionColor: Color(0x553FB950)),
    textTheme: base.textTheme.apply(fontFamily: launcherFont, bodyColor: WallpaperColors.text, displayColor: WallpaperColors.text),
    inputDecorationTheme: const InputDecorationTheme(border: InputBorder.none, labelStyle: TextStyle(color: WallpaperColors.muted), hintStyle: TextStyle(color: WallpaperColors.muted)),
  );
}
