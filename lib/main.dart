import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'core/app_strings.dart';
import 'core/pocketbase_client.dart';
import 'providers/settings_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/splash_screen.dart';

import 'services/deep_link_service.dart';
import 'services/pin_navigation_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Force native Android Photo Picker (visual gallery with multi-select)
  // instead of legacy ACTION_GET_CONTENT file explorer.
  final pickerImpl = ImagePickerPlatform.instance;
  if (pickerImpl is ImagePickerAndroid) {
    pickerImpl.useAndroidPhotoPicker = true;
  }

  // Set system overlay style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );

  // Increase in-memory image cache capacity (128 MB and 1000 images)
  PaintingBinding.instance.imageCache.maximumSizeBytes = 128 * 1024 * 1024;
  PaintingBinding.instance.imageCache.maximumSize = 1000;

  // Initialize PocketBase service with secure persistent storage
  await PocketBaseService.initialize();

  runApp(
    const ProviderScope(
      child: PinberryApp(),
    ),
  );
}

class PinberryApp extends ConsumerStatefulWidget {
  const PinberryApp({super.key});

  @override
  ConsumerState<PinberryApp> createState() => _PinberryAppState();
}

class _PinberryAppState extends ConsumerState<PinberryApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      DeepLinkService.instance.initialize(ref);
    });
  }

  @override
  void dispose() {
    DeepLinkService.instance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeState = ref.watch(themeProvider);
    final settingsState = ref.watch(settingsProvider);

    return MaterialApp(
      navigatorKey: DeepLinkService.navigatorKey,
      navigatorObservers: [PinNavigationController.instance.routeObserver],
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: themeState.lightTheme,
      darkTheme: themeState.darkTheme,
      themeMode: themeState.themeMode,
      locale: Locale(settingsState.languageCode),
      home: const SplashScreen(),
    );
  }
}
