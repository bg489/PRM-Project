import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/data/mock_tasks.dart';
import 'package:flutter_application_1/data/mock_users.dart';
import 'package:flutter_application_1/data/mock_workspaces.dart';
import 'package:flutter_application_1/screens/approval/requirements_approval_screen.dart';
import 'package:flutter_application_1/screens/board/board_configuration_screen.dart';
import 'package:flutter_application_1/screens/calendar/calendar_view_screen.dart';
import 'package:flutter_application_1/screens/task/create_edit_task_screen.dart';
import 'package:flutter_application_1/screens/task/task_detail_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Productivity Manager opens the login screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProductivityManagerApp());
    await tester.pumpAndSettle();

    expect(find.text('Productivity Manager'), findsOneWidget);
    expect(find.byType(TextField), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('task item rename dialog closes without framework errors', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: CreateEditTaskScreen(
          projectId: 'project_test',
          workspaceId: 'workspace_test',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.edit_outlined), findsWidgets);
    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle();

    final dialogField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(dialogField, 'Yêu cầu đã đổi tên');
    await tester.tap(find.widgetWithText(FilledButton, 'Lưu'));
    await tester.pumpAndSettle();

    expect(find.text('Yêu cầu đã đổi tên'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('requirement rejection dialog closes without framework errors', (
    WidgetTester tester,
  ) async {
    String? rejectionReason;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return FilledButton(
                onPressed: () async {
                  rejectionReason = await showDialog<String>(
                    context: context,
                    builder: (_) => const RequirementRejectionDialog(),
                  );
                },
                child: const Text('Từ chối yêu cầu'),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Từ chối yêu cầu'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Cần bổ sung tài liệu');
    await tester.tap(find.widgetWithText(FilledButton, 'Xác nhận'));
    await tester.pumpAndSettle();

    expect(rejectionReason, 'Cần bổ sung tài liệu');
    expect(find.byType(RequirementRejectionDialog), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('approval rejection dialog closes without framework errors', (
    WidgetTester tester,
  ) async {
    String? rejectionReason;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return FilledButton(
                onPressed: () async {
                  rejectionReason = await showDialog<String>(
                    context: context,
                    builder: (_) => const ApprovalRejectionDialog(),
                  );
                },
                child: const Text('Mở màn hình từ chối'),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Mở màn hình từ chối'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Cần chỉnh sửa nội dung');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Xác nhận'));
    await tester.pumpAndSettle();

    expect(rejectionReason, 'Cần chỉnh sửa nội dung');
    expect(find.byType(ApprovalRejectionDialog), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('board column dialog closes without framework errors', (
    WidgetTester tester,
  ) async {
    String? columnName;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return FilledButton(
                onPressed: () async {
                  columnName = await showDialog<String>(
                    context: context,
                    builder: (_) => const BoardColumnNameDialog(
                      title: 'Đổi tên cột',
                      confirmLabel: 'Lưu',
                      icon: Icons.edit_rounded,
                      initialName: 'Đang làm',
                    ),
                  );
                },
                child: const Text('Mở đổi tên cột'),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Mở đổi tên cột'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Đang kiểm tra');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Lưu'));
    await tester.pumpAndSettle();

    expect(columnName, 'Đang kiểm tra');
    expect(find.byType(BoardColumnNameDialog), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('calendar opens current month and filters task by search', (
    WidgetTester tester,
  ) async {
    final today = DateTime.now();
    final dueDate =
        '${today.day.toString().padLeft(2, '0')}/${today.month.toString().padLeft(2, '0')}/${today.year}';
    final tasks = [
      MockTask(
        id: 'calendar_high',
        projectId: mockProjects.first.id,
        title: 'Thiết kế trang báo cáo',
        description: 'Biểu đồ tiến độ',
        assigneeName: mockUsers[2].fullName,
        assigneeAvatar: mockUsers[2].avatarText,
        priority: 'High',
        status: kanbanColumns.first,
        dueDate: dueDate.substring(0, 5),
        dueDateFull: dueDate,
        checklistDone: 0,
        checklistTotal: 2,
        commentCount: 0,
      ),
      MockTask(
        id: 'calendar_low',
        projectId: mockProjects.first.id,
        title: 'Kiểm tra thông báo',
        description: 'Kiểm tra trên Android',
        assigneeName: mockUsers[3].fullName,
        assigneeAvatar: mockUsers[3].avatarText,
        priority: 'Low',
        status: kanbanColumns[1],
        dueDate: dueDate.substring(0, 5),
        dueDateFull: dueDate,
        checklistDone: 1,
        checklistTotal: 1,
        commentCount: 1,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: CalendarViewScreen(
          user: mockUsers[2],
          project: mockProjects.first,
          tasks: tasks,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tháng ${today.month}, ${today.year}'), findsOneWidget);
    expect(find.text('2/2 task'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'bao cao');
    await tester.pump();

    expect(find.text('1/2 task'), findsOneWidget);
    expect(find.text('Thiết kế trang báo cáo'), findsOneWidget);
    expect(find.text('Kiểm tra thông báo'), findsNothing);

    final taskCard = find.text('Thiết kế trang báo cáo');
    await tester.ensureVisible(taskCard);
    await tester.tap(taskCard);
    await tester.pumpAndSettle();

    expect(find.byType(TaskDetailScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
