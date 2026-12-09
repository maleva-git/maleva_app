import 'dart:typed_data';
import 'dart:io';
import 'package:rxdart/subjects.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:maleva/core/utils/app_globals.dart';
import 'package:maleva/features/vessel_changes/push_route.dart' show isVesselPushType, localPayloadForPush;
import 'package:maleva/features/dashboard/forwarding_agent_dashboard/push_route.dart' show rtiStopsTodayType;
import 'package:maleva/features/berth_alarm/push_route.dart' show isBerthAlarmType, berthAlarmPayloadForPush;
import 'dart:io' show File, Platform;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';


FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

final BehaviorSubject<ReceivedNotification> didReceiveLocalNotificationSubject = BehaviorSubject<ReceivedNotification>();

final BehaviorSubject<String?> selectNotificationSubject = BehaviorSubject<String?>();

const MethodChannel platform = MethodChannel('dexterx.dev/flutter_local_notifications_example');

class LocalNotificationService {

  static final FlutterLocalNotificationsPlugin _notificationsPlugin = FlutterLocalNotificationsPlugin();

  /// Creates the high-importance alert channel. Firebase shows a push that arrives while the app is in
  /// the background or closed on the manifest's default channel; when that channel does not exist the
  /// phone files it under a silent "Miscellaneous" channel and nothing pops up. Run at start-up, before
  /// any push can arrive; creating an existing channel again changes nothing.
  static Future<void> createAlertChannel() async {
    if (!Platform.isAndroid) return;
    final android = _notificationsPlugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(AndroidNotificationChannel(
      AppGlobals.channelId,
      AppGlobals.channelName,
      description: AppGlobals.channelDescription,
      importance: Importance.max,
      playSound: true,
      showBadge: false,
    ));
    // Vessel alerts: on Android 8+ the channel decides sound and vibration, and a channel cannot be changed
    // once made, so this one has its own id: the long vibration, no sound.
    await android?.createNotificationChannel(vesselChannel);
    // the quiet vessel channel (Super Admins, owner 2026-10-16): high importance, no sound, no vibration
    await android?.createNotificationChannel(vesselQuietChannel);
    // the forwarding agent's 06:00 alarm (RTI_STOPS_TODAY): the 30-second tone, alarm volume
    await android?.createNotificationChannel(rtiAlarmChannel);
    // the vessel berth alarm (VESSEL_BERTH_ALARM): the same tone on the alarm volume, its own channel
    await android?.createNotificationChannel(berthAlarmChannel);
    // the earlier vessel channels (normal sound, then the alarm tone) are replaced by this one
    for (final old in AppGlobals.oldVesselChannelIds) {
      await android?.deleteNotificationChannel(old);
    }
  }

  /// A long vibration: 1 s, pause, 1 s, pause, 1.5 s, pause, 2 s.
  static final Int64List vesselVibration = Int64List.fromList([0, 1000, 500, 1000, 500, 1500, 500, 2000]);

  static final AndroidNotificationChannel vesselChannel = AndroidNotificationChannel(
    AppGlobals.vesselChannelId,
    AppGlobals.vesselChannelName,
    description: AppGlobals.vesselChannelDescription,
    importance: Importance.max,
    playSound: false,
    enableVibration: true,
    vibrationPattern: vesselVibration,
    enableLights: true,
    ledColor: const Color(0xFFFF6D00),
    showBadge: true,
  );

  /// The quiet vessel channel (owner, 2026-10-16: "for the Super Admin, cut the vibration"): vessel pushes the
  /// backend marks with data `quiet` = "1" pop up at high importance with no sound and no vibration.
  static const AndroidNotificationChannel vesselQuietChannel = AndroidNotificationChannel(
    AppGlobals.vesselQuietChannelId,
    AppGlobals.vesselQuietChannelName,
    description: AppGlobals.vesselQuietChannelDescription,
    importance: Importance.high,
    playSound: false,
    enableVibration: false,
    showBadge: true,
  );

  /// The 06:00 morning alarm (owner, 2026-10-23): plays the 30-second tone res/raw/rti_alarm once, on the alarm
  /// volume (so it rings even when notification sounds are low), with vibration, at maximum importance.
  static final AndroidNotificationChannel rtiAlarmChannel = AndroidNotificationChannel(
    AppGlobals.rtiAlarmChannelId,
    AppGlobals.rtiAlarmChannelName,
    description: AppGlobals.rtiAlarmChannelDescription,
    importance: Importance.max,
    playSound: true,
    sound: const RawResourceAndroidNotificationSound(AppGlobals.rtiAlarmSound),
    audioAttributesUsage: AudioAttributesUsage.alarm,
    enableVibration: true,
    vibrationPattern: vesselVibration,
    showBadge: true,
  );

  /// The vessel berth alarm (owner 2026-11-24): the 30-second tone on the alarm volume, long vibration, maximum
  /// importance, so it rings even when notification sounds are low.
  static final AndroidNotificationChannel berthAlarmChannel = AndroidNotificationChannel(
    AppGlobals.berthAlarmChannelId,
    AppGlobals.berthAlarmChannelName,
    description: AppGlobals.berthAlarmChannelDescription,
    importance: Importance.max,
    playSound: true,
    sound: const RawResourceAndroidNotificationSound(AppGlobals.rtiAlarmSound),
    audioAttributesUsage: AudioAttributesUsage.alarm,
    enableVibration: true,
    vibrationPattern: vesselVibration,
    showBadge: true,
  );

  /// A push of the vessel berth alarm (`data['type']` = `VESSEL_BERTH_ALARM`).
  static bool isBerthAlarmPush(Map<String, dynamic> data) => isBerthAlarmType(data['type']?.toString());

  /// How the berth alarm is shown while the app is open: the alarm channel and tone, insistent (the tone repeats
  /// until the notice is opened or swiped away), alarm category, shown on the lock screen.
  static AndroidNotificationDetails berthAlarmDetails({StyleInformation? style}) => AndroidNotificationDetails(
        AppGlobals.berthAlarmChannelId,
        AppGlobals.berthAlarmChannelName,
        channelDescription: AppGlobals.berthAlarmChannelDescription,
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound(AppGlobals.rtiAlarmSound),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        enableVibration: true,
        vibrationPattern: vesselVibration,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
        ticker: 'Vessel berthing soon',
        additionalFlags: Int32List.fromList([insistentFlag]),
        styleInformation: style,
      );

  /// The local notification payload: a berth alarm keeps its ring screen route, any other push as before.
  static String payloadFor(Map<String, dynamic> data) => berthAlarmPayloadForPush(data) ?? localPayloadForPush(data);

  /// A push of the 06:00 morning notice (`data['type']` = `RTI_STOPS_TODAY`).
  static bool isRtiAlarmPush(Map<String, dynamic> data) => data['type']?.toString() == rtiStopsTodayType;

  /// How the morning alarm is shown while the app is open: the alarm channel and tone, alarm category.
  static AndroidNotificationDetails rtiAlarmDetails({StyleInformation? style}) => AndroidNotificationDetails(
        AppGlobals.rtiAlarmChannelId,
        AppGlobals.rtiAlarmChannelName,
        channelDescription: AppGlobals.rtiAlarmChannelDescription,
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound(AppGlobals.rtiAlarmSound),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        enableVibration: true,
        vibrationPattern: vesselVibration,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
        ticker: 'Trucks coming today',
        styleInformation: style,
      );

  /// How a quiet vessel notice is shown while the app is open: the quiet channel, no sound, no vibration, not
  /// insistent.
  static AndroidNotificationDetails vesselQuietDetails({StyleInformation? style}) => AndroidNotificationDetails(
        AppGlobals.vesselQuietChannelId,
        AppGlobals.vesselQuietChannelName,
        channelDescription: AppGlobals.vesselQuietChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
        playSound: false,
        enableVibration: false,
        category: AndroidNotificationCategory.reminder,
        visibility: NotificationVisibility.public,
        ticker: 'Vessel ETA changed',
        styleInformation: style,
      );

  /// A vessel push the backend marked quiet (data `quiet` = "1", Super Admins): no sound, no vibration.
  static bool isQuietVesselPush(Map<String, dynamic> data) =>
      usesVesselChannel(data) && data['quiet']?.toString() == '1';

  /// The Android details for a push shown while the app is open: quiet vessel, vessel (insistent, long
  /// vibration) or the normal alert channel with [normalStyle].
  static AndroidNotificationDetails foregroundAndroidDetails(Map<String, dynamic> data,
      {required String body, StyleInformation? normalStyle}) {
    if (isBerthAlarmPush(data)) {
      return berthAlarmDetails(style: BigTextStyleInformation(body));
    }
    if (isRtiAlarmPush(data)) {
      return rtiAlarmDetails(style: BigTextStyleInformation(body));
    }
    if (isQuietVesselPush(data)) {
      return vesselQuietDetails(style: BigTextStyleInformation(body));
    }
    if (usesVesselChannel(data)) {
      return vesselDetails(style: BigTextStyleInformation(body));
    }
    return AndroidNotificationDetails(AppGlobals.channelId, AppGlobals.channelName,
        // AppGlobals.channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        channelShowBadge: false, // Disable app icon badge for this channel
        styleInformation: normalStyle);
  }

  /// iOS, app open: every push plays the default sound except a quiet vessel push.
  static bool presentsSound(Map<String, dynamic> data) => !isQuietVesselPush(data);

  /// How a vessel notice is shown while the app is open: the vessel channel, no sound, and insistent (the
  /// vibration repeats until the notice is opened or swiped away), so it is not missed.
  static AndroidNotificationDetails vesselDetails({StyleInformation? style}) => AndroidNotificationDetails(
        AppGlobals.vesselChannelId,
        AppGlobals.vesselChannelName,
        channelDescription: AppGlobals.vesselChannelDescription,
        importance: Importance.max,
        priority: Priority.max,
        playSound: false,
        enableVibration: true,
        vibrationPattern: vesselVibration,
        category: AndroidNotificationCategory.reminder,
        visibility: NotificationVisibility.public,
        ticker: 'Vessel ETA changed',
        additionalFlags: Int32List.fromList([insistentFlag]),
        styleInformation: style,
      );

  /// A push of one of the vessel types (`VESSEL_ETA_CHANGED`, `VESSEL_LINK_NEEDED`, `PTP_SCHEDULE_STALE`,
  /// `PHONE_PUSH_DOWN`, `VESSEL_OMITTED`, `WESTPORTS_UPLOAD_DUE`, `MMSW_SCHEDULE_STALE`, by `data['type']`) is
  /// shown on the vessel channel with the long vibration; every other on the normal one.
  static bool usesVesselChannel(Map<String, dynamic> data) => isVesselPushType(data['type']?.toString());

  /// Android's Notification.FLAG_INSISTENT.
  static const int insistentFlag = 4;

  /// [onTap] gets the tapped notification's payload (the push type, e.g. MAIL_UNREAD; see localPayloadForPush).
  static void initialize(BuildContext context, {void Function(String? payload)? onTap}) {
    _notificationsPlugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
    if (Platform.isIOS) {
      requestIOSPermission() {
        flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()!.requestPermissions(
          alert: true,
          badge: false, // Disabled badge
          sound: true,
        );
      }

      const DarwinInitializationSettings initializationSettingsIOS = DarwinInitializationSettings(
          requestSoundPermission: true,
          requestBadgePermission: false, // Disabled badge
          requestAlertPermission: true,
          // onDidReceiveLocalNotification: (
          //     int id,
          //     String? title,
          //     String? body,
          //     String? payload,
          //     ) async {
          //   didReceiveLocalNotificationSubject.add(
          //     ReceivedNotification(
          //       id: id,
          //       title: title,
          //       body: body,
          //       payload: payload,
          //     ),
          //   );
          // }
          );
      const InitializationSettings initializationSettings = InitializationSettings(iOS: initializationSettingsIOS, macOS: null);

      _notificationsPlugin.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: (response) => onTap?.call(response.payload),
      );
    } else {
      const AndroidInitializationSettings initializationSettingsAndroid = AndroidInitializationSettings("@mipmap/launcher_icon");
      const InitializationSettings initializationSettings = InitializationSettings(
        android: initializationSettingsAndroid,
      );
      _notificationsPlugin.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: (response) => onTap?.call(response.payload),
      );
    }
  }

  static _downloadAndSaveFile(String url, String fileName) async {
    var directory = await  getApplicationDocumentsDirectory();
    var filePath = '${directory.path}/$fileName';
    var response = await http.get(Uri.parse(url));
    var file = File(filePath);
    await file.writeAsBytes(response.bodyBytes);
    return filePath;
  }

  static void display(RemoteMessage message) async {
    try {
      if (Platform.isIOS) {
        dynamic largeIconPath;
        String? imgurl = message.notification!.apple!.imageUrl;
        if (imgurl != "" && imgurl != null) {
          try {
            largeIconPath = await _downloadAndSaveFile(imgurl, 'largeIcon.jpg');
          } on PlatformException {
            largeIconPath = null;
          }
        } else {
          largeIconPath = null;
        }

          AppGlobals.print_(largeIconPath);


        DarwinNotificationDetails iOSPlatformChannelSpecifics = DarwinNotificationDetails(
          attachments: (largeIconPath != null && largeIconPath != "")
              ? [
            DarwinNotificationAttachment(
              largeIconPath,
            )
          ]
              : null,
          presentAlert: true, // Present an alert when the notification is displayed and the application is in the foreground (only from iOS 10 onwards)
          presentBadge: false, // DO NOT present the badge number when the notification is displayed
          // the morning alarm plays its 30-second tone (rti_alarm.caf in the Runner bundle)
          sound: isRtiAlarmPush(message.data) || isBerthAlarmPush(message.data) ? '${AppGlobals.rtiAlarmSound}.caf' : null,
          interruptionLevel: isRtiAlarmPush(message.data) || isBerthAlarmPush(message.data)
              ? InterruptionLevel.timeSensitive
              : null,
          presentSound: presentsSound(message.data), // Play a sound when the notification is displayed and the application is in the foreground (only from iOS 10 onwards)
          // vessel alerts: the iPhone's default notification sound (iOS vibrates only together with a sound;
          // with the ringer switch on silent it is vibration only); a quiet vessel push (Super Admins) has none
          badgeNumber: 0, // Set badge to 0
          // The application's icon badge number
          // attachments: List<IOSNotificationAttachment>?, (only from iOS 10 onwards)
          // subtitle: String?, //Secondary description  (only from iOS 10 onwards)
          // threadIdentifier: String? (only from iOS 10 onwards)
        );
        final id = DateTime.now().millisecondsSinceEpoch ~/ 1000;

        final NotificationDetails notificationDetails = NotificationDetails(
          android: null,
          iOS: iOSPlatformChannelSpecifics,
          linux: null,
          macOS: null,
        );

        await _notificationsPlugin.show(
          id,
          message.notification!.title,
          message.notification!.body,
          notificationDetails,
          payload: payloadFor(message.data),
        );
      } else {
        dynamic largeIconPath;
        String? imgurl = message.notification!.android!.imageUrl;
        if (imgurl != "" && imgurl != null) {
          try {
            largeIconPath = await _downloadAndSaveFile(imgurl, 'largeIcon.jpg');
          } on PlatformException {
            largeIconPath = null;
          }
        } else {
          largeIconPath = null;
        }
        BigPictureStyleInformation bigPictureStyleInformation;
        if (largeIconPath != null) {
          bigPictureStyleInformation = BigPictureStyleInformation(
            FilePathAndroidBitmap(largeIconPath),
            largeIcon: FilePathAndroidBitmap(largeIconPath),
            contentTitle: message.notification!.title,
            summaryText: message.notification!.body,
          );
        } else {
          bigPictureStyleInformation = BigPictureStyleInformation(
            const DrawableResourceAndroidBitmap('@mipmap/launcher_icon'),
            largeIcon: const DrawableResourceAndroidBitmap('@mipmap/launcher_icon'),
            contentTitle: message.notification!.title,
            summaryText: message.notification!.body,
          );
        }
        AndroidNotificationDetails androidPlatformChannelSpecifics = foregroundAndroidDetails(message.data,
            body: message.notification!.body ?? '', normalStyle: bigPictureStyleInformation);
        final id = DateTime.now().millisecondsSinceEpoch ~/ 1000;

        final NotificationDetails notificationDetails = NotificationDetails(
          android: androidPlatformChannelSpecifics,
          iOS: null,
          linux: null,
          macOS: null,
        );

        await _notificationsPlugin.show(
          id,
          message.notification!.title,
          message.notification!.body,
          notificationDetails,
          payload: payloadFor(message.data),
        );
      }
    } on Exception catch (e) {

        AppGlobals.print_(e);

    }
  }
}

class ReceivedNotification {
  ReceivedNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.payload,
  });

  final int id;
  final String? title;
  final String? body;
  final String? payload;
}
