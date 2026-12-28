import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plane/config/config_variables.dart';
import 'package:plane/config/plane_keys.dart';
import 'package:plane/config/server_config.dart';
import 'package:plane/screens/on_boarding/server_url_screen.dart';
import 'package:plane/screens/on_boarding/on_boarding_screen.dart';
import 'package:plane/services/shared_preference_service.dart';
import 'package:plane/provider/provider_list.dart';
import 'package:plane/startup/dependency_resolver.dart';
import 'package:plane/utils/constants.dart';
import 'package:plane/utils/global_functions.dart';
import 'package:posthog_flutter/posthog_flutter.dart';
import 'package:upgrader/upgrader.dart';
import 'package:plane/widgets/readable_error_widget.dart';
import 'app.dart';
import 'config/const.dart';
import 'utils/enums.dart';
// ignore: depend_on_referenced_packages
import 'package:stack_trace/stack_trace.dart' as stack_trace;
import 'utils/app_theme.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';

late String selectedTheme;
void main() async {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  await Future.delayed(const Duration(milliseconds: 300));
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
  // .env is optional: release builds may ship without it (or without a
  // server in it). BASE_API there only prefills the server screen.
  await dotenv.load(fileName: '.env', isOptional: true).catchError((_) {
    dotenv.testLoad(fileInput: '');
  });

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));
  await SharedPrefrenceServices.init();
  if (!ServerConfig.isSet) {
    // No server chosen yet (first launch, or an update from a build with the
    // server baked in): a stored session cannot be tied to a server, so
    // start signed out.
    await SharedPrefrenceServices.clearSession();
  }
  SharedPrefrenceServices.getTokens();
  SharedPrefrenceServices.getUserID();
  // Readable message instead of the red error screen when a widget fails
  // to build (e.g. a field the server no longer sends).
  ReadableErrorWidget.install();
  sentryService();
  FlutterError.demangleStackTrace = (StackTrace stack) {
    if (stack is stack_trace.Trace) return stack.vmTrace;
    if (stack is stack_trace.Chain) return stack.toTrace().vmTrace;
    return stack;
  };
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    WidgetsBinding.instance.addObserver(this);
    DependencyResolver.resolve(ref: ref);
    super.initState();
  }

  @override
  void didChangePlatformBrightness() {
    final themeProvider = ref.read(ProviderList.themeProvider);
    final profileProvider = ref.read(ProviderList.profileProvider);

    if (profileProvider.userProfile.theme != null &&
        profileProvider.userProfile.theme!['theme'] == PlaneKeys.SYSTEM_THEME) {
      final theme = profileProvider.userProfile.theme;

      theme!['theme'] = fromTHEME(theme: THEME.systemPreferences);
      log(theme.toString());
      themeProvider.changeTheme(data: {'theme': theme}, context: null);
    }
    super.didChangePlatformBrightness();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = ref.watch(ProviderList.themeProvider);
    AppTheme.setUiOverlayStyle(
        theme: themeProvider.theme, themeManager: themeProvider.themeManager);
    return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: PlaneKeys.APP_NAME,
        theme: AppTheme.getThemeData(themeProvider.themeManager),
        themeMode: AppTheme.getThemeMode(themeProvider.theme),
        navigatorKey: Const.globalKey,
        navigatorObservers: checkPostHog() ? [PosthogObserver()] : [],
        home: Directionality(
          textDirection: TextDirection.ltr,
          child: Overlay(
            initialEntries: [
              OverlayEntry(builder: (context) {
                final Widget home = !ServerConfig.isSet
                    ? const ServerUrlScreen()
                    : Const.accessToken == null
                        ? const OnBoardingScreen()
                        : const App();
                // UpgradeAlert compares this build with the store listing of
                // the official Plane app (com.plane.so). Builds from source can
                // never match it, so the blocking dialog is opt-in.
                return dotenv.env['ENABLE_UPGRADE_ALERT'] == 'true'
                    ? UpgradeAlert(child: home)
                    : home;
              })
            ],
          ),
        ));
  }

  bool checkPostHog() {
    bool enablePostHog = false;
    if (Config.posthogApiKey != null && Config.posthogApiKey != '') {
      enablePostHog = true;
    } else {
      enablePostHog = false;
    }
    return enablePostHog;
  }
}
