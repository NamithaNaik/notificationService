library notification_service;

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

enum NotificationProvider {
  oneSignal,
  firebase,
}

class NotificationService {
  static NotificationProvider? _provider;

  /// Initialize the notification service
  static Future<void> initialize({
    required NotificationProvider provider,
    String? oneSignalAppId,
    bool oneSignalRequireConsent = false,
    FirebaseOptions? firebaseOptions, // Optional, for web or custom config
  }) async {
    _provider = provider;

    if (_provider == NotificationProvider.oneSignal) {
      if (oneSignalAppId == null) {
        throw ArgumentError(
            "oneSignalAppId is required for OneSignal provider.");
      }
      await OneSignalService.initialize(
        appId: oneSignalAppId,
        requireConsent: oneSignalRequireConsent,
      );
    } else if (_provider == NotificationProvider.firebase) {
      await FirebaseService.initialize(options: firebaseOptions);
    }
  }

  /// Get the current device's notification token or ID
  static Future<String?> getToken() async {
    if (_provider == NotificationProvider.oneSignal) {
      return await OneSignalService.getUserId();
    } else if (_provider == NotificationProvider.firebase) {
      return await FirebaseService.getToken();
    }
    return null;
  }
}

class OneSignalService {
  static bool _initialized = false;

  static Future<void> initialize({
    required String appId,
    bool requireConsent = false,
  }) async {
    if (_initialized) return;

    OneSignal.Debug.setLogLevel(OSLogLevel.verbose);
    OneSignal.Debug.setAlertLevel(OSLogLevel.none);
    OneSignal.initialize(appId);

    if (requireConsent) {
      OneSignal.consentRequired(true);
    }
    _initialized = true;
  }

  static Future<String?> getUserId() async {
    return OneSignal.User.getOnesignalId();
  }

  static Future<void> sendNotification({
    required String appId,
    required String restApiKey,
    required String message,
    List<String>? subscriptionIds,
    String? segment,
  }) async {
    final url = Uri.parse("https://api.onesignal.com/notifications");

    final headers = {
      "Content-Type": "application/json",
      "Authorization": "Basic $restApiKey",
    };

    final body = {
      "app_id": appId,
      "contents": {"en": message},
      "channel_for_external_user_ids": "push",
    };

    if (subscriptionIds != null && subscriptionIds.isNotEmpty) {
      body["include_subscription_ids"] = subscriptionIds;
    } else if (segment != null && segment.isNotEmpty) {
      body["included_segments"] = [segment];
    } else {
      debugPrint(
          "Error: Either subscriptionIds or a segment must be provided.");
      return;
    }

    body.addAll({
      "huawei_category": "MARKETING",
      "huawei_msg_type": "message",
      "priority": 10,
      "ios_interruption_level": "active",
      "ios_badgeType": "None",
      "ttl": 259200,
    });

    try {
      final response = await http.post(
        url,
        headers: headers,
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        debugPrint("Notification sent successfully.");
        debugPrint("OneSignal Response: ${response.body}");
      } else {
        debugPrint(
            "Failed to send notification. Status: ${response.statusCode}");
        debugPrint("Response: ${response.body}");
      }
    } catch (e) {
      debugPrint("Error sending notification: $e");
    }
  }

  static Future<void> sendEmail({
    required String appId,
    required String restApiKey,
    required String email,
    required String subject,
    required String body,
    String fromName = "Trident Tech Labs",
    String? fromAddress,
    String? replyTo,
  }) async {
    final url = Uri.parse("https://api.onesignal.com/notifications?c=email");

    final headers = {
      "Authorization": restApiKey,
      "Content-Type": "application/json",
    };

    final payload = {
      "app_id": appId,
      "target_channel": "email",
      "email_to": [email],
      "email_subject": subject,
      "email_body": body,
      "email_from_name": fromName,
      if (fromAddress != null) "email_from_address": fromAddress,
      if (replyTo != null) "email_reply_to_address": replyTo,
    };

    final response =
        await http.post(url, headers: headers, body: jsonEncode(payload));

    if (response.statusCode == 200) {
      debugPrint("✅ Email sent successfully: ${response.body}");
    } else {
      debugPrint("❌ Failed to send email: ${response.statusCode}");
      debugPrint("Response: ${response.body}");
    }
  }

  /// SMS notification (dummy — replace with real provider if not OneSignal)
  static Future<void> sendSms({
    required String appId,
    required String restApiKey,
    required String phoneNumber,
    required String message,
  }) async {
    final url = Uri.parse("https://api.onesignal.com/notifications?c=sms");

    final headers = {
      "Authorization": restApiKey,
      "Content-Type": "application/json",
    };

    final payload = {
      "app_id": appId,
      "target_channel": "sms",
      "include_phone_numbers": [phoneNumber],
      "contents": {"en": message},
    };

    final response =
        await http.post(url, headers: headers, body: jsonEncode(payload));

    if (response.statusCode == 200) {
      debugPrint("✅ SMS sent successfully: ${response.body}");
    } else {
      debugPrint("❌ Failed to send SMS: ${response.statusCode}");
      debugPrint("Response: ${response.body}");
    }
  }
}

class FirebaseService {
  static bool _initialized = false;

  static Future<void> initialize({FirebaseOptions? options}) async {
    if (_initialized) return;

    if (options != null) {
      await Firebase.initializeApp(options: options);
    } else {
      await Firebase.initializeApp();
    }

    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    _initialized = true;
  }

  static Future<String?> getToken() async {
    return await FirebaseMessaging.instance.getToken();
  }

  static void onMessage(Function(RemoteMessage) handler) {
    FirebaseMessaging.onMessage.listen(handler);
  }

  static void onMessageOpenedApp(Function(RemoteMessage) handler) {
    FirebaseMessaging.onMessageOpenedApp.listen(handler);
  }
}

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint("Handling a background message: ${message.messageId}");
}
