import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/app_config.dart';
import 'core/preview/preview_mode.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'core/widgets/liquid_glass.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: AbsensiApp()));
}

class AbsensiApp extends ConsumerWidget {
  const AbsensiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: AppConfig.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      themeAnimationDuration: AppMotion.themeTransition,
      themeAnimationCurve: Curves.ease,
      routerConfig: router,
      builder: (context, child) {
        final content = LiquidAppWrapper(
          child: child ?? const SizedBox.shrink(),
        );
        if (!kPreviewMode) return content;
        return Stack(
          children: [
            content,
            const PreviewRoleToolbar(),
          ],
        );
      },
    );
  }
}
