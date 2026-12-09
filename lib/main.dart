import 'package:maleva/features/berth_alarm/push_route.dart';
import 'package:maleva/features/auth/presentation/push_mode_gate.dart';
import 'package:maleva/features/mail_monitor/mine/my_unread_mail_cubit.dart';
import 'package:maleva/features/mail_monitor/mine/push_route.dart';
import 'package:maleva/features/notifications/notification_signals.dart';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:maleva/core/theme/my_behaviour.dart';
import 'package:maleva/core/firebase/local_notification_service.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/core/router/app_router.dart';
import 'package:maleva/core/firebase/firebase_options.dart';
import 'package:maleva/splash/splashscreen.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:maleva/features/troubleshoot/data/applog_api.dart';
import 'core/di/injection.dart';
import 'features/auth/data/device_token_listener.dart';
import 'features/auth/data/session_service.dart';
import 'core/utils/app_preferences.dart';

/// Runs in its own isolate while the app is in the background or closed, so it must be a top-level
/// entry point (kept in release builds by the pragma). The phone itself shows the notification.
@pragma('vm:entry-point')
Future<void> backgroundHandler(RemoteMessage message) async {
  AppGlobals.print_(message.data.toString());
  AppGlobals.print_(message.notification?.title);
}

Future cleanTemporaryfiles() async {
  try {
    final dir = await getTemporaryDirectory();

    dir.deleteSync();
  } catch (e) {
    debugPrint(e.toString());
  }
}

Future<void> main() async {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  try {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } on FirebaseException catch (e) {
      print(e);
      if (e.code == 'duplicate-app') {
        Firebase.initializeApp();
      } else {
        rethrow;
      }
    }
    await AppPreferences.init();

    await setupDependencies();
    listenForDeviceTokenChanges(FirebaseMessaging.instance.onTokenRefresh, sl<SessionService>());

    FirebaseMessaging.onBackgroundMessage(backgroundHandler);
    try {
      await LocalNotificationService.createAlertChannel();
    } catch (e) {
      debugPrint('Notification channel not created: $e');
    }
    if (Platform.isIOS) {
      FirebaseMessaging messaging = FirebaseMessaging.instance;
      NotificationSettings settings = await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: false,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: false,
        sound: true,
      );
      AppGlobals.print_('User granted permission: ${settings.authorizationStatus}');
    }

    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
      cleanTemporaryfiles();
  } catch (e, stack) {
    debugPrint("Error during main initialization: $e\n$stack");
    try {
      // no session yet: kept on the phone, sent once someone is signed in
      await AppLogApi.savePendingCrash(
        appVersion: 'Unknown (Startup)',
        screenHistory: 'Main Initialization',
        errorLog: "$e\n$stack",
        userNote: 'Automatic Crash Report from Splash Screen',
      ).timeout(const Duration(seconds: 3));
    } catch (e, stack) { debugPrint("Error caught globally: $e\n$stack"); }
  } finally {
    FlutterNativeSplash.remove();
  }

  runApp(
    SafeArea(
      child: MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  MyApp({super.key});

  hexColor(String colorhexcode) {
    String colornew = '0xff${colorhexcode.replaceAll('#', '')}';
    return int.tryParse(colornew) ?? 0xFF022B50;
  }

  final Map<int, Color> _yellow700Map = {
    50: const Color(0xff022b50),
    100: const Color(0xff022b50),
    200: const Color(0xff022b50),
    300: const Color(0xff022b50),
    400: const Color(0xff022b50),
    500: const Color(0xff022b50),
    600: const Color(0xff022b50),
    700: const Color(0xff022b50),
    800: const Color(0xff022b50),
    900: const Color(0xff022b50),
  };
  @override
  Widget build(BuildContext context) {
    final MaterialColor blue900Swatch =
        MaterialColor(_yellow700Map[400]!.value, _yellow700Map);
    return MaterialApp.router(
      title: 'MALEVA',
      routerConfig: appRouter,
      builder: (context, child) {
        return ScrollConfiguration(
          behavior: MyBehavior(), //Design class page
          child: child ?? Container(),
        );
      },
      theme: ThemeData(
        useMaterial3: false,
        primarySwatch: blue900Swatch,
        primaryColor: blue900Swatch,
        primaryColorLight: blue900Swatch,
      ),
      debugShowCheckedModeBanner: false,
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  _MyHomePageState createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  @override
  void initState() {
    super.initState();
    //#region------FireBase-------
    // a tap on an alert for the other mode (office / driver) asks to switch first (push_mode_gate.dart)
    LocalNotificationService.initialize(context, onTap: PushModeGate.openPayload);

    ///gives you the message on which user taps
    ///and it opened the app from terminated state
    FirebaseMessaging.instance.getInitialMessage().then((message) {
      // opened from a tapped notice: shown once the person reaches their dashboard (after sign-in)
      PendingPushRoute.value = routeForPush(message?.data);
      if (PendingPushRoute.value != null) installPendingPushRouteOpener();
      if (message != null) {
        // Navigator.push(context, MaterialPageRoute(builder: (context) => Home()));
        // AppGlobals.getLocation().then((value) => {
        //       Navigator.pushNamed(context, '/MapPicker'),
        //       // Navigator.pushNamedAndRemoveUntil(context, 'MapPicker', (route) => false)
        //       // Navigator.of(context).push(
        //       //     MaterialPageRoute(builder: (context) => PlacePicker(AppGlobals.googleapikey,displayLocation: AppGlobals.kInitialPosition, ))),
        //     });
        // Navigator.of(context).push(
        //     MaterialPageRoute(builder: (context) => MobileNo()));
      }
    });

    ///forground work
    FirebaseMessaging.onMessage.listen((message) {
      if (message.notification != null) {
        AppGlobals.print_(message.notification!.body);
        AppGlobals.print_(message.notification!.title);
        // final snackbar = SnackBar(
        //   content: Text(message.notification!.title!),
        //   action: SnackBarAction(
        //     label: 'Go',
        //     onPressed: () => null,
        //   ),
        // );
        // ScaffoldMessenger.of(context).showSnackBar(snackbar);
      }
      if (message.data['type']?.toString() == mailUnreadPushType) MyUnreadMailSignals.pushArrived();
      PushModeGate.remember(message.data);
      // any push may change the bell, the dashboard banner and the pinned vessel alerts
      NotificationSignals.changed();
      // iOS already shows it (setForegroundNotificationPresentationOptions in main); a local copy
      // would show it twice. Android shows nothing on its own while the app is open.
      if (!Platform.isIOS) LocalNotificationService.display(message);
      // the vessel berth alarm (vessel-berth-alarm): while the app is open its ring screen opens at once
      openPushRoute(berthAlarmRouteForPush(message.data));
    });

    ///When the app is in background but opened and user taps
    ///on the notification
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      NotificationSignals.changed();
      PushModeGate.openPush(message.data);
      // Navigator.push(context, MaterialPageRoute(builder: (context) => Home()));
    });
    // Navigator.of(context).push(
    //     MaterialPageRoute(builder: (context) => MobileNo()));
    //#endregion
    //#region=====Bluetooth=====
    // bpp.BluetoothPrintPlus.scanResults.listen((event) {});
    //
    // /// listen isScanning
    // bpp.BluetoothPrintPlus.isScanning.listen((event) {
    //   print('********** isScanning: $event **********');
    // });
    //
    // /// listen blue state
    // bpp.BluetoothPrintPlus.blueState.listen((event) {
    //   print('********** blueState change: $event **********');
    // });

    /// listen connect state
    // bpp.BluetoothPrintPlus.connectState.listen((event) {
    //   print('********** connectState change: $event **********');
    //   switch (event) {
    //     case bpp.ConnectState.connected:
    //       AppGlobals.currentconnectionstate = true;
    //       msgshow('Connected Successfully ', "", Colors.white, colour.commonColorred, null,
    //           18.00 - AppGlobals.reducesize, AppGlobals.tll, AppGlobals.tgc, context, 2);
    //       break;
    //     case bpp.ConnectState.disconnected:
    //       AppGlobals.currentconnectionstate = false;
    //       break;
    //   }
    // });

    // /// listen received data
    // bpp.BluetoothPrintPlus.receivedData.listen((data) {
    //   print('********** received data: $data **********');
    //
    //   /// do something...
    // });
    //#endregion
  }

  @override
  Widget build(BuildContext context) {
    SizeConfig.init(context);
    return const Scaffold(
      resizeToAvoidBottomInset: false,
      body: SplashScreen(),
    );
  }
}
