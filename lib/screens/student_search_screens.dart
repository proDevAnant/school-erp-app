import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../utils.dart';
import '../widgets.dart';
import 'admin_screens.dart';
import 'common_screens.dart';
import 'staff_screens.dart';

/* ======================= Student search ======================= */

class StudentSearchScreen extends StatefulWidget {
  const StudentSearchScreen({super.key});

  @override
  State<StudentSearchScreen> createState() => _StudentSearchScreenState();
}

class _StudentSearchScreenState extends State<StudentSearchScreen> {
  List<dynamic> _classes = [];
  int? _classId;
  String _q = '';
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadClasses() async {
    try {
      final c = await ClassCache.get();
      if (mounted) setState(() => _classes = c);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final searched = _q.isNotEmpty || _classId != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Student Search')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Column(children: [
            TextField(
              controller: _search,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: 'Naam, Adm. No, Roll, Mobile, Pita ka naam',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _search.clear();
                          setState(() => _q = '');
                        },
                      ),
              ),
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 450), () {
                  if (mounted) setState(() => _q = v.trim());
                });
              },
              onSubmitted: (v) => setState(() => _q = v.trim()),
            ),
            const SizedBox(height: 10),
            ClassDropdown(
              classes: _classes,
              value: _classId,
              allowAll: true,
              onChanged: (v) => setState(() => _classId = v),
            ),
          ]),
        ),
        Expanded(
          child: !searched
              ? const EmptyView(text: 'Student ka naam ya number likhein,\nya class chunein.', icon: Icons.person_search)
              : ApiView(
                  key: ValueKey('ss-$_classId-$_q'),
                  load: () => Api.get('student_search', {if (_classId != null) 'class_id': _classId, if (_q.isNotEmpty) 'q': _q}),
                  builder: (context, data, reload) {
                    final rows = asList(data).map(asMap).toList();
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      children: [
                        if (rows.isEmpty) const EmptyView(text: 'Koi student nahi mila.', icon: Icons.search_off),
                        if (rows.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text('${rows.length} student mile', style: TextStyle(color: Colors.grey.shade600)),
                          ),
                        for (final r in rows)
                          AppCard(
                            onTap: () => go(context, StudentProfileScreen(studentId: asInt(r['id']), name: asStr(r['name']))),
                            child: Row(children: [
                              _Initials(asStr(r['name'])),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(asStr(r['name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                                  Text('${asStr(r['class_name'], '-')} • Roll ${asStr(r['roll_no'], '-')} • ${asStr(r['admission_no'])}',
                                      style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
                                  if (asStr(r['father_name']).isNotEmpty || asStr(r['phone']).isNotEmpty)
                                    Text([asStr(r['father_name']), asStr(r['phone'])].where((x) => x.isNotEmpty).join(' • '),
                                        style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
                                ]),
                              ),
                              const Icon(Icons.chevron_right),
                            ]),
                          ),
                      ],
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials(this.name);
  final String name;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return CircleAvatar(
      radius: 22,
      backgroundColor: c.withAlpha(30),
      child: Text(initials(name), style: TextStyle(color: c, fontWeight: FontWeight.w800)),
    );
  }
}

/* ======================= Student ki poori profile ======================= */

class StudentProfileScreen extends StatelessWidget {
  const StudentProfileScreen({super.key, required this.studentId, this.name = ''});
  final int studentId;
  final String name;

  String _num(dynamic v) {
    final n = asNum(v);
    return n == n.roundToDouble() ? n.toInt().toString() : n.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(name.isEmpty ? 'Student' : name)),
      body: ApiView(
        load: () => Api.get('student_profile', {'student_id': studentId}),
        builder: (context, data, reload) {
          final d = asMap(data);
          final s = asMap(d['student']);
          final p = asMap(d['parent']);
          final a = asMap(d['attendance']);
          final hw = asMap(d['homework']);
          final f = d['fees'] == null ? null : asMap(d['fees']);
          final results = asList(d['results']).map(asMap).toList();
          final books = asList(d['library']).map(asMap).toList();
          final months = asList(a['months']).map(asMap).toList();
          final absents = asList(a['recent_absent']).map((x) => fmtDate(x)).toList();
          final phone = asStr(p['contact_phone']);
          final pct = a['pct'];
          final pctColor = pct == null ? Colors.grey : (asNum(pct) < 75 ? statusColor('Absent') : statusColor('Present'));

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              HeroCard(
                name: asStr(s['name']),
                lines: [
                  '${asStr(s['class_label'], '-')} • Roll ${asStr(s['roll_no'], '-')}',
                  'Adm: ${asStr(s['admission_no'])} • ${asStr(s['status'])}',
                ],
              ),
              const SizedBox(height: 12),
              Row(children: [
                if (f != null)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async {
                        await go(context, FeeCollectScreen(initialStudentId: studentId));
                        await reload();
                      },
                      icon: const Icon(Icons.payments, size: 18),
                      label: const Text('Fees lein'),
                    ),
                  ),
                if (f != null && phone.isNotEmpty) const SizedBox(width: 8),
                if (phone.isNotEmpty) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => callPhone(context, phone),
                      icon: const Icon(Icons.call, size: 18),
                      label: const Text('Call'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => openWhatsApp(
                        context,
                        phone,
                        'Namaste ${asStr(p['father_name'], 'Abhibhavak')} ji, ${asStr(s['name'])} (${asStr(s['class_label'])}) ke baare mein — ${asStr(Api.school?['name'])}',
                      ),
                      icon: const Icon(Icons.chat, size: 18),
                      label: const Text('WhatsApp'),
                    ),
                  ),
                ],
              ]),
              const SizedBox(height: 12),
              StatRow(children: [
                StatTile(
                  label: 'Attendance',
                  value: pct == null ? '—' : '${_num(pct)}%',
                  icon: Icons.event_available,
                  color: pctColor,
                ),
                if (f != null)
                  StatTile(
                    label: 'Baaki fees',
                    value: money(f['due_now']),
                    icon: Icons.pending_actions,
                    color: asNum(f['due_now']) > 0 ? statusColor('Absent') : statusColor('Present'),
                  ),
                StatTile(
                  label: 'Homework',
                  value: '${asInt(hw['submitted'])}/${asInt(hw['assigned'])}',
                  icon: Icons.menu_book,
                  color: const Color(0xFF7C3AED),
                ),
              ]),

              const SectionTitle('Student ki jaankari'),
              AppCard(
                child: Column(children: [
                  KeyValue('Class', asStr(s['class_label'])),
                  KeyValue('Roll No', asStr(s['roll_no'])),
                  KeyValue('Admission No', asStr(s['admission_no'])),
                  KeyValue('Class Teacher', asStr(s['class_teacher'])),
                  KeyValue('Gender', asStr(s['gender'])),
                  KeyValue('Janm tithi', s['dob'] == null ? '' : fmtDate(s['dob'])),
                  KeyValue('Blood Group', asStr(s['blood_group'])),
                  KeyValue('Admission date', s['admission_date'] == null ? '' : fmtDate(s['admission_date'])),
                  KeyValue('Mobile', asStr(s['phone'])),
                  KeyValue('Pata', asStr(s['address'])),
                ]),
              ),

              const SectionTitle('Mata-Pita'),
              AppCard(
                child: Column(children: [
                  KeyValue('Pita', asStr(p['father_name'])),
                  KeyValue('Mata', asStr(p['mother_name'])),
                  KeyValue('Vyavsay', asStr(p['occupation'])),
                  KeyValue('Mobile', asStr(p['phone'])),
                  KeyValue('Pata', asStr(p['address'])),
                ]),
              ),

              if (f != null) ...[
                SectionTitle('Fees — ${asStr(f['session'])}'),
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    KeyValue('Kul fees', money(f['total_fee'])),
                    KeyValue('Jama', money(f['total_paid'])),
                    KeyValue('Ab tak baaki', money(f['due_now']), bold: true),
                    KeyValue('Session ka kul baaki', money(f['total_due'])),
                    if (asList(f['pending']).isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Baaki: ${asList(f['pending']).map((x) => asStr(x)).join(', ')}',
                          style: TextStyle(color: statusColor('Absent'), fontSize: 12.5)),
                    ],
                  ]),
                ),
                for (final r in asList(f['receipts']).map(asMap))
                  AppCard(
                    onTap: () => go(context, ReceiptScreen(receiptNo: asStr(r['receipt_no']), admin: true)),
                    child: Row(children: [
                      const Icon(Icons.receipt_long, color: Color(0xFF0D9488)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(asStr(r['receipt_no']), style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text('${fmtDate(r['date'])} • ${asStr(r['mode'])}', style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
                        ]),
                      ),
                      Text(money(r['amount']), style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                  ),
              ],

              const SectionTitle('Attendance (is session)'),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  KeyValue('Present', '${asInt(a['present'])}'),
                  KeyValue('Absent', '${asInt(a['absent'])}'),
                  KeyValue('Late / Half-day', '${asInt(a['late'])} / ${asInt(a['half_day'])}'),
                  if (months.isNotEmpty) const SizedBox(height: 8),
                  for (final m in months)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        SizedBox(width: 74, child: Text(asStr(m['label']), style: const TextStyle(fontSize: 12.5))),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: (asNum(m['pct']) / 100).clamp(0.0, 1.0).toDouble(),
                              minHeight: 8,
                              backgroundColor: const Color(0xFFEEF1F5),
                            ),
                          ),
                        ),
                        SizedBox(width: 50, child: Text('${_num(m['pct'])}%', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                      ]),
                    ),
                  if (absents.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('Haal ki absent: ${absents.join(', ')}', style: TextStyle(color: Colors.grey.shade700, fontSize: 12.5)),
                  ],
                ]),
              ),

              const SectionTitle('Exam Results'),
              if (results.isEmpty) const AppCard(child: Text('Abhi koi exam result nahi.')),
              for (final g in results)
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(asStr(g['exam']), style: const TextStyle(fontWeight: FontWeight.w800))),
                      if (g['published'] != true) const StatusChip('Publish nahi', color: Color(0xFFD97706)),
                    ]),
                    const SizedBox(height: 4),
                    Text('${_num(g['obtained'])}/${_num(g['max'])} • ${_num(g['pct'])}% • ${asStr(g['grade'])}',
                        style: TextStyle(fontWeight: FontWeight.w700, color: g['passed'] == true ? statusColor('Present') : statusColor('Absent'))),
                    const Divider(height: 16),
                    for (final r in asList(g['rows']).map(asMap))
                      KeyValue(asStr(r['subject']), '${_num(r['marks'])} / ${_num(r['full_marks'])}'),
                  ]),
                ),

              if (books.isNotEmpty) ...[
                const SectionTitle('Library — issue kitabein'),
                AppCard(
                  child: Column(children: [
                    for (final b in books) KeyValue(asStr(b['title']), 'Wapsi: ${fmtDate(b['due_date'])}'),
                  ]),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
