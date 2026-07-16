import 'package:flutter/material.dart';
import '../../data/mock_tasks.dart';
import '../../data/mock_workspaces.dart';
import '../../data/mock_users.dart';
import '../../utils/app_navigation.dart';
import '../../utils/app_theme.dart';
import '../../utils/search_utils.dart';
import '../task/task_detail_screen.dart';

class CalendarViewScreen extends StatefulWidget {
  final MockUser user;
  final MockProject project;
  final List<MockTask> tasks;

  const CalendarViewScreen({
    super.key,
    required this.user,
    required this.project,
    required this.tasks,
  });

  @override
  State<CalendarViewScreen> createState() => _CalendarViewScreenState();
}

class _CalendarViewScreenState extends State<CalendarViewScreen> {
  late DateTime currentMonth;
  late DateTime selectedDate;
  final TextEditingController searchController = TextEditingController();
  String selectedStatus = 'all';
  String selectedPriority = 'all';

  @override
  void initState() {
    super.initState();

    final today = DateTime.now();
    currentMonth = DateTime(today.year, today.month, 1);
    selectedDate = DateTime(today.year, today.month, today.day);
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  void goToPreviousMonth() {
    setState(() {
      currentMonth = DateTime(currentMonth.year, currentMonth.month - 1, 1);
      selectedDate = DateTime(currentMonth.year, currentMonth.month, 1);
    });
  }

  void goToNextMonth() {
    setState(() {
      currentMonth = DateTime(currentMonth.year, currentMonth.month + 1, 1);
      selectedDate = DateTime(currentMonth.year, currentMonth.month, 1);
    });
  }

  List<MockTask> getTasksByDate(DateTime date) {
    return filteredTasks.where((task) {
      final taskDate = parseTaskDate(
        task.dueDateFull.isNotEmpty ? task.dueDateFull : task.dueDate,
      );
      return taskDate != null &&
          taskDate.day == date.day &&
          taskDate.month == date.month &&
          taskDate.year == date.year;
    }).toList();
  }

  List<MockTask> getTasksForDay(int day) {
    return filteredTasks.where((task) {
      final taskDate = parseTaskDate(
        task.dueDateFull.isNotEmpty ? task.dueDateFull : task.dueDate,
      );
      return taskDate != null &&
          taskDate.day == day &&
          taskDate.month == currentMonth.month &&
          taskDate.year == currentMonth.year;
    }).toList();
  }

  DateTime? parseTaskDate(String dueDate) {
    final parts = dueDate.split('/');
    if (parts.length < 2) return null;
    final day = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final year = parts.length >= 3
        ? int.tryParse(parts[2])
        : DateTime.now().year;
    if (day == null || month == null || year == null) return null;

    final parsed = DateTime(year, month, day);
    if (parsed.day != day || parsed.month != month || parsed.year != year) {
      return null;
    }
    return parsed;
  }

  List<MockTask> get filteredTasks {
    final search = normalizeSearchText(searchController.text);
    return widget.tasks.where((task) {
      final matchesStatus =
          selectedStatus == 'all' || task.status == selectedStatus;
      final matchesPriority =
          selectedPriority == 'all' || task.priority == selectedPriority;
      final matchesSearch =
          search.isEmpty ||
          normalizeSearchText(task.title).contains(search) ||
          normalizeSearchText(task.description).contains(search) ||
          normalizeSearchText(task.assigneeName).contains(search);

      return matchesStatus && matchesPriority && matchesSearch;
    }).toList();
  }

  List<String> get statusOptions {
    final statuses = widget.tasks.map((task) => task.status).toSet().toList();
    statuses.sort((first, second) {
      final firstIndex = kanbanColumns.indexOf(first);
      final secondIndex = kanbanColumns.indexOf(second);
      if (firstIndex == -1 && secondIndex == -1) {
        return first.compareTo(second);
      }
      if (firstIndex == -1) return 1;
      if (secondIndex == -1) return -1;
      return firstIndex.compareTo(secondIndex);
    });
    return statuses;
  }

  int get daysInMonth {
    return DateTime(currentMonth.year, currentMonth.month + 1, 0).day;
  }

  int get firstWeekdayOfMonth {
    return DateTime(currentMonth.year, currentMonth.month, 1).weekday;
  }

  String get monthTitle {
    final monthNames = [
      'Tháng 1',
      'Tháng 2',
      'Tháng 3',
      'Tháng 4',
      'Tháng 5',
      'Tháng 6',
      'Tháng 7',
      'Tháng 8',
      'Tháng 9',
      'Tháng 10',
      'Tháng 11',
      'Tháng 12',
    ];

    return '${monthNames[currentMonth.month - 1]}, ${currentMonth.year}';
  }

  Future<void> openTaskDetail(MockTask task) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TaskDetailScreen(
          task: task,
          currentUser: widget.user,
          workspaceId: widget.project.workspaceId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedTasks = getTasksByDate(selectedDate);
    final visibleTasks = filteredTasks;
    final totalDueTasks = visibleTasks.length;
    final highTasks = visibleTasks
        .where((task) => task.priority == 'High')
        .length;

    return Scaffold(
      bottomNavigationBar: _CalendarBottomNavBar(
        user: widget.user,
        project: widget.project,
        tasks: widget.tasks,
      ),
      body: SafeArea(
        child: Column(
          children: [
            _CalendarHeader(
              projectName: widget.project.name,
              projectCode: widget.project.code,
              totalTasks: totalDueTasks,
              highTasks: highTasks,
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 90),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _MonthController(
                      title: monthTitle,
                      onPrevious: goToPreviousMonth,
                      onNext: goToNextMonth,
                    ),

                    const SizedBox(height: 16),

                    _CalendarFilterCard(
                      searchController: searchController,
                      statuses: statusOptions,
                      selectedStatus: selectedStatus,
                      selectedPriority: selectedPriority,
                      visibleCount: visibleTasks.length,
                      totalCount: widget.tasks.length,
                      onSearchChanged: (_) => setState(() {}),
                      onStatusChanged: (value) {
                        setState(() => selectedStatus = value);
                      },
                      onPriorityChanged: (value) {
                        setState(() => selectedPriority = value);
                      },
                    ),

                    const SizedBox(height: 16),

                    _CalendarCard(
                      daysInMonth: daysInMonth,
                      firstWeekdayOfMonth: firstWeekdayOfMonth,
                      currentMonth: currentMonth,
                      selectedDate: selectedDate,
                      getTasksForDay: getTasksForDay,
                      onDateSelected: (date) {
                        setState(() {
                          selectedDate = date;
                        });
                      },
                    ),

                    const SizedBox(height: 18),

                    const _PriorityLegend(),

                    const SizedBox(height: 20),

                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Việc cần xong ngày ${formatFullDate(selectedDate)}',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: context.appTextColor,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0E7FF),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${selectedTasks.length} task',
                            style: const TextStyle(
                              color: Color(0xFF4338CA),
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    if (selectedTasks.isEmpty)
                      const _EmptySelectedDate()
                    else
                      ...selectedTasks.map(
                        (task) => _CalendarTaskCard(
                          task: task,
                          onTap: () => openTaskDetail(task),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String formatFullDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }
}

class _CalendarHeader extends StatelessWidget {
  final String projectName;
  final String projectCode;
  final int totalTasks;
  final int highTasks;
  final VoidCallback onBack;

  const _CalendarHeader({
    required this.projectName,
    required this.projectCode,
    required this.totalTasks,
    required this.highTasks,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF2563EB), Color(0xFF4F46E5)],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              InkWell(
                onTap: onBack,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: Colors.white,
                    size: 19,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      projectCode,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Lịch biểu công việc',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.calendar_month_rounded,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _HeaderStatCard(
                  label: 'Tổng deadline',
                  value: '$totalTasks',
                  icon: Icons.task_alt_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _HeaderStatCard(
                  label: 'Ưu tiên cao',
                  value: '$highTasks',
                  icon: Icons.flag_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderStatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _HeaderStatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 22),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CalendarFilterCard extends StatelessWidget {
  final TextEditingController searchController;
  final List<String> statuses;
  final String selectedStatus;
  final String selectedPriority;
  final int visibleCount;
  final int totalCount;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onStatusChanged;
  final ValueChanged<String> onPriorityChanged;

  const _CalendarFilterCard({
    required this.searchController,
    required this.statuses,
    required this.selectedStatus,
    required this.selectedPriority,
    required this.visibleCount,
    required this.totalCount,
    required this.onSearchChanged,
    required this.onStatusChanged,
    required this.onPriorityChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: context.isDarkMode ? 0.22 : 0.05,
            ),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tìm và lọc lịch',
                  style: TextStyle(
                    color: context.appTextColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0E7FF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$visibleCount/$totalCount task',
                  style: const TextStyle(
                    color: Color(0xFF4338CA),
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            decoration: _calendarInputDecoration(
              'Tìm tên task, mô tả hoặc người thực hiện',
              icon: Icons.search_rounded,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: ValueKey('calendar-status-$selectedStatus'),
                  initialValue: selectedStatus,
                  isExpanded: true,
                  decoration: _calendarInputDecoration('Trạng thái'),
                  items: [
                    const DropdownMenuItem(value: 'all', child: Text('Tất cả')),
                    ...statuses.map(
                      (status) => DropdownMenuItem(
                        value: status,
                        child: Text(status, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) onStatusChanged(value);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: ValueKey('calendar-priority-$selectedPriority'),
                  initialValue: selectedPriority,
                  isExpanded: true,
                  decoration: _calendarInputDecoration('Ưu tiên'),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('Tất cả')),
                    DropdownMenuItem(value: 'High', child: Text('Cao')),
                    DropdownMenuItem(
                      value: 'Medium',
                      child: Text('Trung bình'),
                    ),
                    DropdownMenuItem(value: 'Low', child: Text('Thấp')),
                  ],
                  onChanged: (value) {
                    if (value != null) onPriorityChanged(value);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

InputDecoration _calendarInputDecoration(String label, {IconData? icon}) {
  return InputDecoration(
    labelText: label,
    prefixIcon: icon == null ? null : Icon(icon),
    filled: true,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: BorderSide.none,
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
  );
}

class _MonthController extends StatelessWidget {
  final String title;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const _MonthController({
    required this.title,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _RoundIconButton(icon: Icons.chevron_left_rounded, onTap: onPrevious),
        Expanded(
          child: Center(
            child: Text(
              title,
              style: TextStyle(
                color: context.appTextColor,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
        _RoundIconButton(icon: Icons.chevron_right_rounded, onTap: onNext),
      ],
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _RoundIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: context.appSurface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: context.isDarkMode ? 0.22 : 0.06,
              ),
              blurRadius: 14,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Icon(icon, color: const Color(0xFF4F46E5), size: 28),
      ),
    );
  }
}

class _CalendarCard extends StatelessWidget {
  final int daysInMonth;
  final int firstWeekdayOfMonth;
  final DateTime currentMonth;
  final DateTime selectedDate;
  final List<MockTask> Function(int day) getTasksForDay;
  final void Function(DateTime date) onDateSelected;

  const _CalendarCard({
    required this.daysInMonth,
    required this.firstWeekdayOfMonth,
    required this.currentMonth,
    required this.selectedDate,
    required this.getTasksForDay,
    required this.onDateSelected,
  });

  @override
  Widget build(BuildContext context) {
    final totalCells = daysInMonth + firstWeekdayOfMonth - 1;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: context.isDarkMode ? 0.22 : 0.06,
            ),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          const Row(
            children: [
              _WeekdayLabel(label: 'T2'),
              _WeekdayLabel(label: 'T3'),
              _WeekdayLabel(label: 'T4'),
              _WeekdayLabel(label: 'T5'),
              _WeekdayLabel(label: 'T6'),
              _WeekdayLabel(label: 'T7'),
              _WeekdayLabel(label: 'CN'),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 8,
              crossAxisSpacing: 6,
              childAspectRatio: 0.82,
            ),
            itemBuilder: (context, index) {
              final dayNumber = index - firstWeekdayOfMonth + 2;

              if (dayNumber < 1 || dayNumber > daysInMonth) {
                return const SizedBox();
              }

              final date = DateTime(
                currentMonth.year,
                currentMonth.month,
                dayNumber,
              );

              final tasks = getTasksForDay(dayNumber);

              final isSelected =
                  selectedDate.day == dayNumber &&
                  selectedDate.month == currentMonth.month &&
                  selectedDate.year == currentMonth.year;

              return _CalendarDayCell(
                day: dayNumber,
                tasks: tasks,
                isSelected: isSelected,
                onTap: () => onDateSelected(date),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _WeekdayLabel extends StatelessWidget {
  final String label;

  const _WeekdayLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          label,
          style: TextStyle(
            color: context.appMutedTextColor,
            fontWeight: FontWeight.w900,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  final int day;
  final List<MockTask> tasks;
  final bool isSelected;
  final VoidCallback onTap;

  const _CalendarDayCell({
    required this.day,
    required this.tasks,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final highCount = tasks.where((task) => task.priority == 'High').length;
    final mediumCount = tasks.where((task) => task.priority == 'Medium').length;
    final lowCount = tasks.where((task) => task.priority == 'Low').length;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF4F46E5)
              : context.appSurfaceContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF4F46E5)
                : context.appBorderColor,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$day',
              style: TextStyle(
                color: isSelected ? Colors.white : context.appTextColor,
                fontWeight: FontWeight.w900,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (highCount > 0) const _PriorityDot(color: Color(0xFFEF4444)),
                if (mediumCount > 0)
                  const _PriorityDot(color: Color(0xFFF59E0B)),
                if (lowCount > 0) const _PriorityDot(color: Color(0xFF22C55E)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PriorityDot extends StatelessWidget {
  final Color color;

  const _PriorityDot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      margin: const EdgeInsets.symmetric(horizontal: 1.5),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _PriorityLegend extends StatelessWidget {
  const _PriorityLegend();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: context.isDarkMode ? 0.2 : 0.04,
            ),
            blurRadius: 14,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _LegendItem(label: 'Cao', color: Color(0xFFEF4444)),
          _LegendItem(label: 'Trung bình', color: Color(0xFFF59E0B)),
          _LegendItem(label: 'Thấp', color: Color(0xFF22C55E)),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final String label;
  final Color color;

  const _LegendItem({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _PriorityDot(color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            color: context.appTextColor,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}

class _CalendarTaskCard extends StatelessWidget {
  final MockTask task;
  final VoidCallback onTap;

  const _CalendarTaskCard({required this.task, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final config = _getPriorityConfig(task.priority);
    final progress = task.checklistTotal == 0
        ? 0.0
        : task.checklistDone / task.checklistTotal;

    return Semantics(
      button: true,
      label: 'Mở chi tiết task ${task.title}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.appSurface,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: context.isDarkMode ? 0.22 : 0.06,
                ),
                blurRadius: 16,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 7,
                height: 88,
                decoration: BoxDecoration(
                  color: config.color,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      style: TextStyle(
                        color: context.appTextColor,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: const Color(0xFF6366F1),
                          child: Text(
                            task.assigneeAvatar,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            task.assigneeName,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.appMutedTextColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: config.color.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            config.label,
                            style: TextStyle(
                              color: config.color,
                              fontWeight: FontWeight.w900,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text(
                          '${task.checklistDone}/${task.checklistTotal}',
                          style: TextStyle(
                            color: context.appTextColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 6,
                              backgroundColor: context.appBorderColor,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Color(0xFF4F46E5),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  _PriorityConfig _getPriorityConfig(String priority) {
    switch (priority) {
      case 'High':
        return _PriorityConfig(label: 'Cao', color: const Color(0xFFEF4444));
      case 'Medium':
        return _PriorityConfig(
          label: 'Trung bình',
          color: const Color(0xFFF59E0B),
        );
      default:
        return _PriorityConfig(label: 'Thấp', color: const Color(0xFF22C55E));
    }
  }
}

class _PriorityConfig {
  final String label;
  final Color color;

  _PriorityConfig({required this.label, required this.color});
}

class _EmptySelectedDate extends StatelessWidget {
  const _EmptySelectedDate();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: context.isDarkMode ? 0.2 : 0.04,
            ),
            blurRadius: 14,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            Icons.event_available_outlined,
            size: 44,
            color: context.appMutedTextColor,
          ),
          const SizedBox(height: 10),
          Text(
            'Không có task nào đến hạn trong ngày này',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.appMutedTextColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CalendarBottomNavBar extends StatelessWidget {
  final MockUser user;
  final MockProject project;
  final List<MockTask> tasks;

  const _CalendarBottomNavBar({
    required this.user,
    required this.project,
    required this.tasks,
  });

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: 2,
      height: 72,
      onDestinationSelected: (index) {
        if (index == 0) {
          AppNavigation.goHome(context);
        }

        if (index == 1) {
          AppNavigation.goBoard(context: context, user: user, project: project);
        }

        if (index == 2) {
          return;
        }

        if (index == 3) {
          AppNavigation.goAnalytics(
            context: context,
            user: user,
            project: project,
            tasks: tasks,
          );
        }

        if (index == 4) {
          AppNavigation.goProfile(
            context: context,
            user: user,
            project: project,
            tasks: tasks,
          );
        }
      },
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'Trang chủ',
        ),
        NavigationDestination(
          icon: Icon(Icons.grid_view_outlined),
          selectedIcon: Icon(Icons.grid_view_rounded),
          label: 'Bảng',
        ),
        NavigationDestination(
          icon: Icon(Icons.calendar_month_outlined),
          selectedIcon: Icon(Icons.calendar_month_rounded),
          label: 'Lịch',
        ),
        NavigationDestination(
          icon: Icon(Icons.bar_chart_outlined),
          selectedIcon: Icon(Icons.bar_chart_rounded),
          label: 'Phân tích',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Cá nhân',
        ),
      ],
    );
  }
}
