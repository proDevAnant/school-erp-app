import 'package:flutter/material.dart';

import '../api.dart';
import '../config.dart';
import '../main.dart';
import '../utils.dart';
import '../widgets.dart';
import 'admin_screens.dart';
import 'common_screens.dart';
import 'staff_screens.dart';
import 'student_screens.dart';
import 'student_search_screens.dart';

/// Login ke baad role ke hisaab se dashboard
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      await Api.refreshMe();
      applySchoolColor();
      if (mounted) setState(() {});
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final role = Api.role;
    final Widget body;
    final List<MenuItem> menu;
    if (role == 'student') {
      body = const StudentDashboard();
      menu = studentMenu;
    } else if (role == 'teacher') {
      body = const TeacherDashboard();
      menu = teacherMenu;
    } else {
      body = const AdminDashboard();
      menu = adminMenu;
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(asStr(Api.school?['name'], AppConfig.appName), maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Notice',
            icon: const Icon(Icons.campaign_outlined),
            onPressed: () => go(context, const NoticesScreen()),
          ),
          IconButton(
            tooltip: 'Profile',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => go(context, const ProfileScreen()),
          ),
        ],
      ),
      drawer: _AppDrawer(menu: menu),
      body: body,
    );
  }
}

class _AppDrawer extends StatelessWidget {
  const _AppDrawer({required this.menu});
  final List<MenuItem> menu;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    final name = asStr(Api.user?['name']);
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            color: c,
            padding: EdgeInsets.fromLTRB(18, MediaQuery.of(context).padding.top + 22, 18, 20),
            child: Row(
              children: [
                Avatar(name, size: 52, photo: asStr(Api.user?['photo'])),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                      Text(roleLabel(Api.role), style: const TextStyle(color: Colors.white70)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          for (final m in menu)
            ListTile(
              leading: Icon(m.icon, color: m.color),
              title: Text(m.label),
              onTap: () {
                Navigator.pop(context);
                go(context, m.page());
              },
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Logout'),
            onTap: () => logoutFlow(context),
          ),
        ],
      ),
    );
  }
}

String roleLabel(String r) {
  switch (r) {
    case 'student':
      return 'Student';
    case 'teacher':
      return 'Teacher';
    case 'superadmin':
      return 'Super Admin';
    default:
      return 'Admin';
  }
}

/* ======================= Menus ======================= */

final List<MenuItem> studentMenu = [
  MenuItem('Attendance', Icons.event_available_rounded, const Color(0xFF16A34A), () => const StudentAttendanceScreen()),
  MenuItem('Homework', Icons.menu_book_rounded, const Color(0xFF7C3AED), () => const StudentHomeworkScreen()),
  MenuItem('Result', Icons.emoji_events_rounded, const Color(0xFFD97706), () => const StudentResultsScreen()),
  MenuItem('Fees', Icons.account_balance_wallet_rounded, const Color(0xFF2563EB), () => const StudentFeesScreen()),
  MenuItem('Timetable', Icons.schedule_rounded, const Color(0xFF0891B2), () => const TimetableScreen(action: 'student_timetable')),
  MenuItem('Notice', Icons.campaign_rounded, const Color(0xFFDB2777), () => const NoticesScreen()),
];

final List<MenuItem> teacherMenu = [
  MenuItem('Student Search', Icons.person_search_rounded, const Color(0xFF4F46E5), () => const StudentSearchScreen()),
  MenuItem('Attendance', Icons.how_to_reg_rounded, const Color(0xFF16A34A), () => const MarkAttendanceScreen()),
  MenuItem('Homework', Icons.menu_book_rounded, const Color(0xFF7C3AED), () => const HomeworkManageScreen()),
  MenuItem('Exam & Marks', Icons.edit_note_rounded, const Color(0xFFD97706), () => const ExamsScreen()),
  MenuItem('Timetable', Icons.schedule_rounded, const Color(0xFF0891B2), () => const TimetableScreen(action: 'teacher_timetable')),
  MenuItem('Notice', Icons.campaign_rounded, const Color(0xFFDB2777), () => const NoticesScreen()),
  MenuItem('Profile', Icons.person_rounded, const Color(0xFF475569), () => const ProfileScreen()),
];

final List<MenuItem> adminMenu = [
  MenuItem('Fees Jama', Icons.payments_rounded, const Color(0xFF2563EB), () => const FeeCollectScreen()),
  MenuItem('Fees Report', Icons.receipt_long_rounded, const Color(0xFF0D9488), () => const FeeRecentScreen()),
  MenuItem('Baaki Fees', Icons.pending_actions_rounded, const Color(0xFFDC2626), () => const FeeDefaultersScreen()),
  MenuItem('Student Search', Icons.person_search_rounded, const Color(0xFF4F46E5), () => const StudentSearchScreen()),
  MenuItem('Attendance', Icons.how_to_reg_rounded, const Color(0xFF16A34A), () => const MarkAttendanceScreen()),
  MenuItem('Result Publish', Icons.emoji_events_rounded, const Color(0xFFD97706), () => const ResultsPublishScreen()),
  MenuItem('Exam & Marks', Icons.edit_note_rounded, const Color(0xFFEA580C), () => const ExamsScreen()),
  MenuItem('Homework', Icons.menu_book_rounded, const Color(0xFF7C3AED), () => const HomeworkManageScreen()),
  MenuItem('Timetable', Icons.schedule_rounded, const Color(0xFF0891B2), () => const TimetableManageScreen()),
  MenuItem('Notice', Icons.campaign_rounded, const Color(0xFFDB2777), () => const NoticesScreen()),
  MenuItem('Profile', Icons.person_rounded, const Color(0xFF475569), () => const ProfileScreen()),
];

/* ======================= Student ======================= */

class StudentDashboard extends StatelessWidget {
  const StudentDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    return ApiView(
      load: () => Api.get('student_dashboard'),
      builder: (context, data, reload) {
        final d = asMap(data);
        final p = asMap(d['profile']);
        final today = asStr(d['today_status']);
        final last = d['last_result'] == null ? null : asMap(d['last_result']);
        final tt = asList(d['today_timetable']);
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            HeroCard(
              name: asStr(Api.user?['name']),
              photo: asStr(Api.user?['photo']),
              lines: [
                asStr(p['class_name']),
                'Roll No: ${asStr(p['roll_no'], '—')}   •   Adm No: ${asStr(p['admission_no'])}',
              ],
            ),
            const SizedBox(height: 14),
            StatRow(children: [
              StatTile(label: 'Attendance', value: '${asInt(d['attendance_pct'])}%', icon: Icons.event_available, color: const Color(0xFF16A34A)),
              StatTile(label: 'Homework baaki', value: '${asInt(d['pending_homework'])}', icon: Icons.menu_book, color: const Color(0xFF7C3AED)),
              StatTile(label: 'Fees jama', value: money(d['fees_paid']), icon: Icons.account_balance_wallet, color: const Color(0xFF2563EB)),
            ]),
            if (today.isNotEmpty) ...[
              const SizedBox(height: 12),
              AppCard(
                child: Row(children: [
                  const Icon(Icons.today_rounded),
                  const SizedBox(width: 10),
                  const Expanded(child: Text('Aaj ki attendance', style: TextStyle(fontWeight: FontWeight.w700))),
                  StatusChip(today),
                ]),
              ),
            ],
            const SectionTitle('Menu'),
            MenuGrid(items: studentMenu, onReturn: reload),
            if (last != null) ...[
              const SectionTitle('Pichhla result'),
              AppCard(
                onTap: () => go(context, const StudentResultsScreen()),
                child: Row(children: [
                  const Icon(Icons.emoji_events_rounded, color: Color(0xFFD97706), size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(asStr(last['name']), style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text('${asNum(last['pct'])}%  •  ${asStr(last['division'])}', style: TextStyle(color: Colors.grey.shade700)),
                    ]),
                  ),
                  StatusChip(asStr(last['grade'])),
                ]),
              ),
            ],
            SectionTitle('Aaj ka timetable (${weekDaysHindi[weekDays[DateTime.now().weekday > 6 ? 5 : DateTime.now().weekday - 1]] ?? ''})'),
            if (tt.isEmpty || DateTime.now().weekday == 7)
              const AppCard(child: Text('Aaj koi period nahi hai.'))
            else
              for (final t in tt) _periodTile(asMap(t), asStr(asMap(t)['teacher_name'])),
            NoticePreview(notices: asList(d['notices'])),
          ],
        );
      },
    );
  }
}

Widget _periodTile(Map<String, dynamic> t, String sub) {
  return AppCard(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    child: Row(children: [
      SizedBox(
        width: 74,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(fmtTime(t['start_time']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          Text(fmtTime(t['end_time']), style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
        ]),
      ),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(asStr(t['subject_name'], 'Period'), style: const TextStyle(fontWeight: FontWeight.w700)),
          if (sub.isNotEmpty) Text(sub, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        ]),
      ),
      if (asStr(t['room_no']).isNotEmpty) Text('Room ${asStr(t['room_no'])}', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
    ]),
  );
}

class NoticePreview extends StatelessWidget {
  const NoticePreview({super.key, required this.notices});
  final List<dynamic> notices;

  @override
  Widget build(BuildContext context) {
    if (notices.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Taaza notice',
            trailing: TextButton(onPressed: () => go(context, const NoticesScreen()), child: const Text('Sab dekhein'))),
        for (final n in notices)
          AppCard(
            onTap: () => go(context, const NoticesScreen()),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (asBool(asMap(n)['is_pinned'])) const Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.push_pin, size: 16, color: Colors.orange)),
                Expanded(child: Text(asStr(asMap(n)['title']), style: const TextStyle(fontWeight: FontWeight.w700))),
              ]),
              const SizedBox(height: 4),
              Text(asStr(asMap(n)['content']), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey.shade700)),
            ]),
          ),
      ],
    );
  }
}

/* ======================= Teacher ======================= */

class TeacherDashboard extends StatelessWidget {
  const TeacherDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    return ApiView(
      load: () => Api.get('teacher_dashboard'),
      builder: (context, data, reload) {
        final d = asMap(data);
        final p = asMap(d['profile']);
        final classes = asList(d['classes']);
        final tt = asList(d['today_timetable']);
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            HeroCard(
              name: asStr(Api.user?['name']),
              photo: asStr(Api.user?['photo']),
              lines: [
                [asStr(p['designation']), asStr(p['department'])].where((x) => x.isNotEmpty).join(' • '),
                if (asStr(p['employee_id']).isNotEmpty) 'Emp ID: ${asStr(p['employee_id'])}',
              ],
            ),
            const SizedBox(height: 14),
            StatRow(children: [
              StatTile(label: 'Meri classes', value: '${classes.length}', icon: Icons.class_, color: const Color(0xFF0891B2)),
              StatTile(label: 'Homework diye', value: '${asInt(d['homework_count'])}', icon: Icons.menu_book, color: const Color(0xFF7C3AED)),
              StatTile(label: 'Jaanchna baaki', value: '${asInt(d['submissions_to_check'])}', icon: Icons.fact_check, color: const Color(0xFFD97706)),
            ]),
            const SectionTitle('Menu'),
            MenuGrid(items: teacherMenu, onReturn: reload),
            SectionTitle('Aaj ke period (${tt.length})'),
            if (tt.isEmpty)
              const AppCard(child: Text('Aaj aapka koi period nahi hai.'))
            else
              for (final t in tt) _periodTile(asMap(t), className(asMap(t))),
            if (classes.isNotEmpty) ...[
              const SectionTitle('Meri classes'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in classes)
                    ActionChip(
                      avatar: const Icon(Icons.how_to_reg, size: 18),
                      label: Text(className(asMap(c))),
                      onPressed: () => go(context, MarkAttendanceScreen(initialClassId: asInt(asMap(c)['id']))),
                    ),
                ],
              ),
            ],
            NoticePreview(notices: asList(d['notices'])),
          ],
        );
      },
    );
  }
}

/* ======================= Admin ======================= */

class AdminDashboard extends StatelessWidget {
  const AdminDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    return ApiView(
      load: () => Api.get('admin_dashboard'),
      builder: (context, data, reload) {
        final d = asMap(data);
        final att = asMap(d['today_attendance']);
        final recent = asList(d['recent_payments']);
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            HeroCard(
              name: asStr(Api.user?['name']),
              photo: asStr(Api.user?['photo']),
              lines: [roleLabel(Api.role), asStr(Api.school?['name'])],
            ),
            const SizedBox(height: 14),
            StatRow(children: [
              StatTile(label: 'Students', value: '${asInt(d['students'])}', icon: Icons.groups_rounded, color: const Color(0xFF2563EB)),
              StatTile(label: 'Teachers', value: '${asInt(d['teachers'])}', icon: Icons.co_present, color: const Color(0xFF7C3AED)),
              StatTile(label: 'Classes', value: '${asInt(d['classes'])}', icon: Icons.class_, color: const Color(0xFF0891B2)),
            ]),
            const SizedBox(height: 10),
            StatRow(children: [
              StatTile(label: 'Aaj ki fees', value: money(d['fees_today']), icon: Icons.payments, color: const Color(0xFF16A34A)),
              StatTile(label: 'Is mahine', value: money(d['fees_month']), icon: Icons.calendar_month, color: const Color(0xFF0D9488)),
            ]),
            const SizedBox(height: 10),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Aaj ki attendance', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  StatusChip('Present ${asInt(att['Present'])}', color: statusColor('Present')),
                  StatusChip('Absent ${asInt(att['Absent'])}', color: statusColor('Absent')),
                  StatusChip('Late ${asInt(att['Late'])}', color: statusColor('Late')),
                  StatusChip('Half-Day ${asInt(att['Half-Day'])}', color: statusColor('Half-Day')),
                ]),
                if (asInt(d['pending_leaves']) > 0 || asInt(d['new_enquiries']) > 0) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Pending leave: ${asInt(d['pending_leaves'])}   •   Nayi enquiry: ${asInt(d['new_enquiries'])}  (website par dekhein)',
                    style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                  ),
                ],
              ]),
            ),
            const SectionTitle('Menu'),
            MenuGrid(items: adminMenu, onReturn: reload),
            if (recent.isNotEmpty) ...[
              SectionTitle('Haal ki fees',
                  trailing: TextButton(onPressed: () => go(context, const FeeRecentScreen()), child: const Text('Sab dekhein'))),
              for (final r in recent)
                AppCard(
                  onTap: () => go(context, ReceiptScreen(receiptNo: asStr(asMap(r)['receipt_no']), admin: true)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(asStr(asMap(r)['student_name']), style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('${asStr(asMap(r)['fee_name'], 'Fee')} • ${fmtDate(asMap(r)['payment_date'])}',
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                      ]),
                    ),
                    Text(money(asMap(r)['paid_amount']), style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF16A34A))),
                  ]),
                ),
            ],
            NoticePreview(notices: asList(d['notices'])),
          ],
        );
      },
    );
  }
}
