import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/mock_tasks.dart';
import '../data/mock_users.dart';
import '../services/app_data_service.dart';
import '../screens/task/task_detail_screen.dart';
import 'app_navigation.dart';

class LocalNotificationSettings {
  final bool masterEnabled;
  final bool taskAssignedEnabled;
  final bool deadlineEnabled;
  final bool commentEnabled;
  final bool approvalEnabled;
  final bool taskUpdatedEnabled;
  final bool soundEnabled;
  final bool vibrationEnabled;

  const LocalNotificationSettings({
    this.masterEnabled = true,
    this.taskAssignedEnabled = true,
    this.deadlineEnabled = true,
    this.commentEnabled = true,
    this.approvalEnabled = true,
    this.taskUpdatedEnabled = true,
    this.soundEnabled = true,
    this.vibrationEnabled = true,
  });

  LocalNotificationSettings copyWith({
    bool? masterEnabled,
    bool? taskAssignedEnabled,
    bool? deadlineEnabled,
    bool? commentEnabled,
    bool? approvalEnabled,
    bool? taskUpdatedEnabled,
    bool? soundEnabled,
    bool? vibrationEnabled,
  }) {
    return LocalNotificationSettings(
      masterEnabled: masterEnabled ?? this.masterEnabled,
      taskAssignedEnabled: taskAssignedEnabled ?? this.taskAssignedEnabled,
      deadlineEnabled: deadlineEnabled ?? this.deadlineEnabled,
      commentEnabled: commentEnabled ?? this.commentEnabled,
      approvalEnabled: approvalEnabled ?? this.approvalEnabled,
      taskUpdatedEnabled: taskUpdatedEnabled ?? this.taskUpdatedEnabled,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
    );
  }

  bool categoryEnabled(String category) {
    if (!masterEnabled) return false;
    return switch (category) {
      AppNotificationService.categoryTaskAssigned => taskAssignedEnabled,
      AppNotificationService.categoryDeadline => deadlineEnabled,
      AppNotificationService.categoryComment => commentEnabled,
      AppNotificationService.categoryApproval => approvalEnabled,
      AppNotificationService.categoryTaskUpdated => taskUpdatedEnabled,
      _ => true,
    };
  }
}

class AppNotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const String categoryTaskAssigned = 'taskAssigned';
  static const String categoryDeadline = 'deadline';
  static const String categoryComment = 'comment';
  static const String categoryApproval = 'approval';
  static const String categoryTaskUpdated = 'taskUpdated';

  static const String settingMasterEnabled =
      'productivity_manager_notification_enabled';
  static const String settingTaskAssigned =
      'productivity_manager_notification_task_assigned';
  static const String settingDeadline =
      'productivity_manager_notification_deadline';
  static const String settingComment =
      'productivity_manager_notification_comment';
  static const String settingApproval =
      'productivity_manager_notification_approval';
  static const String settingTaskUpdated =
      'productivity_manager_notification_task_updated';
  static const String settingSound = 'productivity_manager_notification_sound';
  static const String settingVibration =
      'productivity_manager_notification_vibration';

  static const String _channelId = 'productivity_manager_channel';
  static const String _channelName = 'Productivity Manager';
  static const String _channelDescription =
      'Thông báo task, bình luận, deadline và duyệt yêu cầu';

  static const AndroidNotificationChannel _androidChannel =
      AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDescription,
        importance: Importance.high,
      );

  static String? _pendingLaunchPayload;
  static const String _deliveredNotificationKeyPrefix =
      'pm_delivered_notification_ids_';
  static const String _notificationPermissionRequestedKey =
      'pm_notification_permission_requested';
  static const String _scheduledTaskIdsKeyPrefix = 'pm_scheduled_task_ids_';

  static Future<void> init() async {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );

    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_androidChannel);

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp == true) {
      _pendingLaunchPayload = launchDetails?.notificationResponse?.payload;
    }
  }

  static Future<void> handlePendingLaunchPayload() async {
    final payload = _pendingLaunchPayload;
    if (payload == null || payload.isEmpty) return;
    _pendingLaunchPayload = null;
    await _openPayload(payload);
  }

  static Future<void> syncForUser(
    MockUser user, {
    bool scheduleDeadlines = true,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_notificationPermissionRequestedKey) != true) {
        await requestPermission();
        await prefs.setBool(_notificationPermissionRequestedKey, true);
      }
    } catch (_) {}

    try {
      final notifications = await AppDataService.fetchNotifications(
        userId: user.id,
      );
      final prefs = await SharedPreferences.getInstance();
      final deliveredKey = '$_deliveredNotificationKeyPrefix${user.id}';
      final delivered = (prefs.getStringList(deliveredKey) ?? const <String>[])
          .toSet();

      for (final notification in notifications.reversed) {
        if (notification.isRead || delivered.contains(notification.id)) {
          continue;
        }
        final category = switch (notification.type) {
          'TASK_ASSIGNED' => categoryTaskAssigned,
          'COMMENT_ADDED' => categoryComment,
          'CHAT_MESSAGE' => categoryComment,
          'APPROVAL_SUBMITTED' ||
          'APPROVAL_APPROVED' ||
          'APPROVAL_REJECTED' => categoryApproval,
          'PROJECT_MEMBER_REMOVED' => categoryTaskUpdated,
          _ => categoryTaskUpdated,
        };
        await showInstantNotification(
          notification.title,
          notification.message,
          id: notification.id.hashCode & 0x7fffffff,
          category: category,
          payload: jsonEncode({
            'type': notification.type,
            'taskId': notification.taskId,
            'projectId': notification.projectId,
          }),
        );
        delivered.add(notification.id);
      }

      final recentIds = delivered.toList();
      if (recentIds.length > 300) {
        recentIds.removeRange(0, recentIds.length - 300);
      }
      await prefs.setStringList(deliveredKey, recentIds);
    } catch (_) {}

    if (scheduleDeadlines) {
      try {
        final tasks = await AppDataService.fetchTasks(assigneeId: user.id);
        final prefs = await SharedPreferences.getInstance();
        final scheduledKey = '$_scheduledTaskIdsKeyPrefix${user.id}';
        final previousTaskIds = (prefs.getStringList(scheduledKey) ?? const [])
            .toSet();
        final currentTaskIds = tasks.map((task) => task.id).toSet();
        for (final removedTaskId in previousTaskIds.difference(
          currentTaskIds,
        )) {
          await cancelTaskDeadlineReminders(removedTaskId);
        }
        for (final task in tasks) {
          await scheduleTaskDeadlineReminder(task);
        }
        await prefs.setStringList(scheduledKey, currentTaskIds.toList());
      } catch (_) {}
    }
  }

  static Future<bool> requestPermission() async {
    final androidGranted = await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();

    final iosGranted = await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);

    return androidGranted ?? iosGranted ?? true;
  }

  static Future<LocalNotificationSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    return LocalNotificationSettings(
      masterEnabled: prefs.getBool(settingMasterEnabled) ?? true,
      taskAssignedEnabled: prefs.getBool(settingTaskAssigned) ?? true,
      deadlineEnabled: prefs.getBool(settingDeadline) ?? true,
      commentEnabled: prefs.getBool(settingComment) ?? true,
      approvalEnabled: prefs.getBool(settingApproval) ?? true,
      taskUpdatedEnabled: prefs.getBool(settingTaskUpdated) ?? true,
      soundEnabled: prefs.getBool(settingSound) ?? true,
      vibrationEnabled: prefs.getBool(settingVibration) ?? true,
    );
  }

  static Future<void> saveSettings(LocalNotificationSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(settingMasterEnabled, settings.masterEnabled);
    await prefs.setBool(settingTaskAssigned, settings.taskAssignedEnabled);
    await prefs.setBool(settingDeadline, settings.deadlineEnabled);
    await prefs.setBool(settingComment, settings.commentEnabled);
    await prefs.setBool(settingApproval, settings.approvalEnabled);
    await prefs.setBool(settingTaskUpdated, settings.taskUpdatedEnabled);
    await prefs.setBool(settingSound, settings.soundEnabled);
    await prefs.setBool(settingVibration, settings.vibrationEnabled);

    if (!settings.masterEnabled) {
      await cancelAllNotifications();
    }
  }

  static Future<void> setSetting({
    bool? masterEnabled,
    bool? taskAssignedEnabled,
    bool? deadlineEnabled,
    bool? commentEnabled,
    bool? approvalEnabled,
    bool? taskUpdatedEnabled,
    bool? soundEnabled,
    bool? vibrationEnabled,
  }) async {
    final current = await loadSettings();
    await saveSettings(
      current.copyWith(
        masterEnabled: masterEnabled,
        taskAssignedEnabled: taskAssignedEnabled,
        deadlineEnabled: deadlineEnabled,
        commentEnabled: commentEnabled,
        approvalEnabled: approvalEnabled,
        taskUpdatedEnabled: taskUpdatedEnabled,
        soundEnabled: soundEnabled,
        vibrationEnabled: vibrationEnabled,
      ),
    );
  }

  static Future<void> showInstantNotification(
    String title,
    String body, {
    int? id,
    String? payload,
    String category = '',
  }) async {
    final settings = await loadSettings();
    if (!settings.categoryEnabled(category)) return;

    await _plugin.show(
      id: id ?? DateTime.now().millisecondsSinceEpoch.remainder(2147483647),
      title: title,
      body: body,
      notificationDetails: _notificationDetails(settings),
      payload: payload,
    );
  }

  static Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
    String category = categoryDeadline,
  }) async {
    final settings = await loadSettings();
    if (!settings.categoryEnabled(category)) return;
    if (scheduledDate.isBefore(DateTime.now())) return;

    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(scheduledDate, tz.local),
        notificationDetails: _notificationDetails(settings),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
    } on PlatformException catch (error) {
      if (error.code != 'exact_alarms_not_permitted') rethrow;
    }
  }

  static Future<void> scheduleTaskDeadlineReminder(MockTask task) async {
    final deadline = _parseTaskDeadline(task);
    if (deadline == null) return;

    await cancelTaskDeadlineReminders(task.id);

    final payload = jsonEncode({
      'type': 'TASK_DEADLINE',
      'taskId': task.id,
      'projectId': task.projectId,
    });

    final reminders = [
      MapEntry(1, deadline.subtract(const Duration(days: 1))),
      MapEntry(2, deadline.subtract(const Duration(hours: 1))),
      MapEntry(3, deadline),
    ];

    for (final reminder in reminders) {
      final scheduled = reminder.value;
      if (scheduled.isBefore(DateTime.now())) continue;
      await scheduleNotification(
        id: _deadlineNotificationId(task.id, reminder.key),
        title: reminder.key == 3
            ? 'Đến hạn công việc'
            : 'Sắp đến hạn công việc',
        body:
            'Task ${task.title} sẽ đến hạn vào ${task.dueDateFull.isNotEmpty ? task.dueDateFull : task.dueDate}',
        scheduledDate: scheduled,
        payload: payload,
        category: categoryDeadline,
      );
    }
  }

  static Future<void> cancelTaskDeadlineReminders(String taskId) async {
    for (var offset = 1; offset <= 3; offset++) {
      await cancelNotification(_deadlineNotificationId(taskId, offset));
    }
  }

  static Future<void> cancelNotification(int id) async {
    await _plugin.cancel(id: id);
  }

  static Future<void> cancelAllNotifications() async {
    await _plugin.cancelAll();
  }

  static Future<void> cancelAll() => cancelAllNotifications();

  static Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) {
    return showInstantNotification(title, body, id: id, payload: payload);
  }

  static Future<void> showNotificationEnabledTest() async {
    await showInstantNotification(
      'Thông báo đã bật',
      'Bạn sẽ nhận thông báo khi có task, bình luận hoặc deadline mới.',
      id: 1001,
      payload: jsonEncode({'type': 'DASHBOARD'}),
    );
  }

  static Future<void> showTaskAssigned({
    String? taskTitle,
    MockTask? task,
  }) async {
    final title = task?.title ?? taskTitle ?? 'Task mới';
    await showInstantNotification(
      'Bạn có công việc mới',
      'Bạn vừa được giao task: $title',
      payload: _taskPayload('TASK_ASSIGNED', task),
      category: categoryTaskAssigned,
    );
  }

  static Future<void> showDeadlineReminder({
    String? taskTitle,
    String? dueDate,
    MockTask? task,
  }) async {
    final title = task?.title ?? taskTitle ?? 'Task';
    final deadline = task?.dueDateFull.isNotEmpty == true
        ? task!.dueDateFull
        : task?.dueDate ?? dueDate ?? '';
    await showInstantNotification(
      'Sắp đến hạn công việc',
      'Task $title sẽ đến hạn vào $deadline',
      payload: _taskPayload('TASK_DEADLINE', task),
      category: categoryDeadline,
    );
  }

  static Future<void> showCommentAdded(MockTask task) async {
    await showInstantNotification(
      'Bình luận mới',
      'Có bình luận mới trong task: ${task.title}',
      payload: _taskPayload('COMMENT_ADDED', task),
      category: categoryComment,
    );
  }

  static Future<void> showTaskUpdated(MockTask task) async {
    await showInstantNotification(
      'Công việc đã được cập nhật',
      'Task ${task.title} vừa có thay đổi mới',
      payload: _taskPayload('TASK_UPDATED', task),
      category: categoryTaskUpdated,
    );
  }

  static Future<void> showApprovalResult({
    required MockTask task,
    required bool approved,
  }) async {
    await showInstantNotification(
      approved ? 'Yêu cầu đã được phê duyệt' : 'Yêu cầu bị từ chối',
      approved
          ? 'Yêu cầu trong task ${task.title} đã được quản lý phê duyệt'
          : 'Task ${task.title} cần chỉnh sửa theo phản hồi của quản lý',
      payload: _taskPayload(
        approved ? 'APPROVAL_APPROVED' : 'APPROVAL_REJECTED',
        task,
      ),
      category: categoryApproval,
    );
  }

  static NotificationDetails _notificationDetails(
    LocalNotificationSettings settings,
  ) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        playSound: settings.soundEnabled,
        enableVibration: settings.vibrationEnabled,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: settings.soundEnabled,
      ),
    );
  }

  static DateTime? _parseTaskDeadline(MockTask task) {
    final raw = task.dueDateFull.isNotEmpty ? task.dueDateFull : task.dueDate;
    final parts = raw.split('/');
    if (parts.length < 2) return null;

    final day = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final year = parts.length >= 3
        ? int.tryParse(parts[2])
        : DateTime.now().year;

    if (day == null || month == null || year == null) return null;
    return DateTime(year, month, day, 9);
  }

  static int _deadlineNotificationId(String taskId, int offset) {
    var hash = 0;
    for (final codeUnit in taskId.codeUnits) {
      hash = (hash * 31 + codeUnit) % 200000000;
    }
    return hash * 10 + offset;
  }

  static String? _taskPayload(String type, MockTask? task) {
    if (task == null) return jsonEncode({'type': type});
    return jsonEncode({
      'type': type,
      'taskId': task.id,
      'projectId': task.projectId,
    });
  }

  static void _handleNotificationResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    _openPayload(payload);
  }

  static Future<void> _openPayload(String payload) async {
    final navigator = appNavigatorKey.currentState;
    if (navigator == null) {
      _pendingLaunchPayload = payload;
      return;
    }

    Map<String, dynamic> data;
    try {
      data = jsonDecode(payload) as Map<String, dynamic>;
    } catch (_) {
      navigator.popUntil((route) => route.isFirst);
      return;
    }

    final taskId = data['taskId']?.toString();
    if (taskId == null || taskId.isEmpty) {
      navigator.popUntil((route) => route.isFirst);
      return;
    }

    try {
      final user = await AppDataService.fetchCurrentUser();
      final detail = await AppDataService.fetchTaskDetail(taskId);
      if (user == null) {
        navigator.popUntil((route) => route.isFirst);
        return;
      }

      navigator.push(
        MaterialPageRoute(
          builder: (_) =>
              TaskDetailScreen(task: detail.task, currentUser: user),
        ),
      );
    } catch (_) {
      navigator.popUntil((route) => route.isFirst);
    }
  }
}
