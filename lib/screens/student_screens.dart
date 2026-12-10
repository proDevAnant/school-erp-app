import 'package:flutter/material.dart';

import '../api.dart';
import '../utils.dart';
import '../widgets.dart';
import 'common_screens.dart';

/* ======================= Attendance (mahine ka calendar) ======================= */

class StudentAttendanceScreen extends StatefulWidget {
  const StudentAttendanceScreen({super.key});

  @override
  State<StudentAttendanceScreen> createState() => _StudentAttendanceScreenState();
}

class _StudentAttendanceScreenState extends State<StudentAttendanceScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  String get _monthKey => '${_month.year}-${two(_month.month)}';

  void _shift(int delta) {
    final next = DateTime(_month.year, _month.month + delta);
    final now = DateTime.now();
    if (next.isAfter(DateTime(now.year, now.month))) return;
    setState(() => _month = next);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isCurrent = _month.year == now.year && _month.month == now.month;
    return Scaffold(
      appBar: AppBar(title: const Text('Meri Attendance')),
      body: Column(children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(children: [
            IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
            Expanded(
              child: Text('${fullMonthNames[_month.month - 1]} ${_month.year}',
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            IconButton(onPressed: isCurrent ? null : () => _shift(1), icon: const Icon(Icons.chevron_right)),
          ]),
        ),
        Expanded(
          child: ApiView(
            key: ValueKey(_monthKey),
            load: () => Api.get('student_attendance', {'month': _monthKey}),
            builder: (context, data, reload) {
              final d = asMap(data);
              final byDate = <String, String>{};
              for (final r in asList(d['records'])) {
                byDate[asStr(asMap(r)['date'])] = asStr(asMap(r)['status']);
              }
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  StatRow(children: [
                    StatTile(label: 'Present', value: '${asInt(d['present'])}', icon: Icons.check_circle, color: statusColor('Present')),
                    StatTile(label: 'Absent', value: '${asInt(d['absent'])}', icon: Icons.cancel, color: statusColor('Absent')),
                    StatTile(label: 'Late / Half', value: '${asInt(d['late']) + asInt(d['half_day'])}', icon: Icons.schedule, color: statusColor('Late')),
                    StatTile(label: 'Pratishat', value: '${asInt(d['pct'])}%', icon: Icons.percent),
                  ]),
                  const SizedBox(height: 14),
                  AppCard(child: _MonthGrid(month: _month, byDate: byDate)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 12, runSpacing: 6, children: [
                    for (final s in ['Present', 'Absent', 'Late', 'Half-Day'])
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(width: 12, height: 12, decoration: BoxDecoration(color: statusColor(s), borderRadius: BorderRadius.circular(3))),
                        const SizedBox(width: 5),
                        Text(s, style: const TextStyle(fontSize: 12)),
                      ]),
                  ]),
                  if (asInt(d['total']) == 0)
                    const EmptyView(text: 'Is mahine ki attendance abhi nahi lagi hai.', icon: Icons.event_busy),
                ],
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.month, required this.byDate});
  final DateTime month;
  final Map<String, String> byDate;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final offset = first.weekday % 7; // Sunday = 0
    final cells = <Widget>[];
    for (final h in ['Ra', 'So', 'Ma', 'Bu', 'Gu', 'Sh', 'Sa']) {
      cells.add(Center(child: Text(h, style: TextStyle(fontWeight: FontWeight.w700, color: Colors.grey.shade600, fontSize: 12))));
    }
    for (var k = 0; k < offset; k++) {
      cells.add(const SizedBox.shrink());
    }
    final today = ymd(DateTime.now());
    for (var day = 1; day <= days; day++) {
      final key = '${month.year}-${two(month.month)}-${two(day)}';
      final st = byDate[key];
      final col = st == null ? null : statusColor(st);
      cells.add(Container(
        margin: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: col ?? Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: key == today ? Border.all(color: Colors.black87, width: 1.5) : null,
        ),
        alignment: Alignment.center,
        child: Text('$day', style: TextStyle(color: col != null ? Colors.white : Colors.black87, fontWeight: FontWeight.w700)),
      ));
    }
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: cells,
    );
  }
}

/* ======================= Homework ======================= */

class StudentHomeworkScreen extends StatefulWidget {
  const StudentHomeworkScreen({super.key});

  @override
  State<StudentHomeworkScreen> createState() => _StudentHomeworkScreenState();
}

class _StudentHomeworkScreenState extends State<StudentHomeworkScreen> {
  final _key = GlobalKey<ApiViewState>();

  String _status(Map<String, dynamic> h) {
    final s = asStr(h['sub_status']);
    if (s.isNotEmpty) return s;
    return asBool(h['overdue']) ? 'Overdue' : 'Pending';
  }

  Future<void> _open(Map<String, dynamic> h) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _HomeworkSheet(h: h),
    );
    if (done == true) _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Homework')),
      body: ApiView(
        key: _key,
        load: () => Api.get('student_homework'),
        builder: (context, data, reload) {
          final list = asList(data).map(asMap).toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (list.isEmpty) const EmptyView(text: 'Abhi koi homework nahi hai.', icon: Icons.menu_book_outlined),
              for (final h in list)
                AppCard(
                  onTap: () => _open(h),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(asStr(h['title']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                      StatusChip(_status(h)),
                    ]),
                    const SizedBox(height: 6),
                    Text(
                      [asStr(h['subject_name']), asStr(h['teacher_name'])].where((x) => x.isNotEmpty).join(' • '),
                      style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Row(children: [
                      Icon(Icons.event, size: 15, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text('Jama karne ki aakhri tareekh: ${fmtDate(h['due_date'])}', style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
                    ]),
                  ]),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _HomeworkSheet extends StatefulWidget {
  const _HomeworkSheet({required this.h});
  final Map<String, dynamic> h;

  @override
  State<_HomeworkSheet> createState() => _HomeworkSheetState();
}

class _HomeworkSheetState extends State<_HomeworkSheet> {
  late final TextEditingController _answer = TextEditingController(text: asStr(widget.h['my_answer']));
  bool _busy = false;

  Future<void> _submit() async {
    if (_answer.text.trim().isEmpty) {
      toast(context, 'Pehle apna jawab likhein.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('student_homework_submit', {'homework_id': widget.h['id'], 'remarks': _answer.text.trim()}));
      if (!mounted) return;
      toast(context, asStr(r['status']) == 'Late' ? 'Jama ho gaya (der se).' : 'Homework jama ho gaya!');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.h;
    final graded = asStr(h['sub_status']) == 'Graded';
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(asStr(h['title']), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('${asStr(h['subject_name'], 'Homework')} • Aakhri tareekh ${fmtDate(h['due_date'])}', style: TextStyle(color: Colors.grey.shade700)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12)),
            child: SelectableText(asStr(h['description'], 'Koi vivaran nahi diya gaya.'), style: const TextStyle(height: 1.45)),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _answer,
            enabled: !graded,
            minLines: 4,
            maxLines: 10,
            decoration: const InputDecoration(labelText: 'Mera jawab / remarks', alignLabelWithHint: true),
          ),
          const SizedBox(height: 14),
          if (graded)
            const Text('Teacher ne ise check kar liya hai.', textAlign: TextAlign.center)
          else
            FilledButton.icon(
              onPressed: _busy ? null : _submit,
              icon: const Icon(Icons.upload_rounded),
              label: Text(asStr(h['sub_status']).isEmpty ? 'Jama karein' : 'Dobara jama karein'),
            ),
        ]),
      ),
    );
  }
}

/* ======================= Results ======================= */

class StudentResultsScreen extends StatelessWidget {
  const StudentResultsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mera Result')),
      body: ApiView(
        load: () => Api.get('student_results'),
        builder: (context, data, reload) {
          final groups = asList(data).map(asMap).toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (groups.isEmpty) const EmptyView(text: 'Abhi koi result publish nahi hua hai.', icon: Icons.emoji_events_outlined),
              for (var k = 0; k < groups.length; k++) _ExamCard(g: groups[k], initiallyOpen: k == 0),
            ],
          );
        },
      ),
    );
  }
}

class _ExamCard extends StatelessWidget {
  const _ExamCard({required this.g, required this.initiallyOpen});
  final Map<String, dynamic> g;
  final bool initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final passed = asBool(g['passed']);
    final rows = asList(g['rows']).map(asMap).toList();
    return AppCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyOpen,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          title: Text(asStr(g['name']), style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text('${asNum(g['pct'])}%', style: const TextStyle(fontWeight: FontWeight.w800)),
              StatusChip(asStr(g['grade'])),
              StatusChip(asStr(g['division']), color: passed ? statusColor('Pass') : statusColor('Fail')),
            ]),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                  decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(8)),
                  child: const Row(children: [
                    Expanded(flex: 5, child: Text('Vishay', style: TextStyle(fontWeight: FontWeight.w700))),
                    Expanded(flex: 3, child: Text('Ank', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700))),
                    Expanded(flex: 2, child: Text('Grade', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700))),
                  ]),
                ),
                for (final r in rows)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEEF1F6)))),
                    child: Row(children: [
                      Expanded(
                        flex: 5,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(asStr(r['subject']), style: const TextStyle(fontWeight: FontWeight.w600)),
                          if (asStr(r['remarks']).isNotEmpty)
                            Text(asStr(r['remarks']), style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                        ]),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text('${_fmt(r['marks'])} / ${_fmt(r['full_marks'])}',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.w800, color: asBool(r['pass']) ? Colors.black87 : statusColor('Fail'))),
                      ),
                      Expanded(flex: 2, child: Center(child: StatusChip(asStr(r['grade'])))),
                    ]),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(children: [
                    const Expanded(flex: 5, child: Text('Kul', style: TextStyle(fontWeight: FontWeight.w800))),
                    Expanded(
                      flex: 3,
                      child: Text('${_fmt(g['obtained'])} / ${_fmt(g['max'])}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900)),
                    ),
                    Expanded(flex: 2, child: Center(child: StatusChip(passed ? 'Pass' : 'Fail'))),
                  ]),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  String _fmt(dynamic v) {
    final x = asNum(v);
    return x == x.roundToDouble() ? x.toInt().toString() : x.toStringAsFixed(1);
  }
}

/* ======================= Fees ======================= */

class StudentFeesScreen extends StatelessWidget {
  const StudentFeesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fees')),
      body: ApiView(
        load: () => Api.get('student_fees'),
        builder: (context, data, reload) {
          final d = asMap(data);
          final items = asList(d['items']).map(asMap).toList();
          final payments = asList(d['payments']).map(asMap).toList();
          final monthly = <String, List<Map<String, dynamic>>>{};
          final oneTime = <Map<String, dynamic>>[];
          for (final it in items) {
            if (asStr(it['frequency']) == 'monthly') {
              monthly.putIfAbsent(asStr(it['fee_name']), () => []).add(it);
            } else {
              oneTime.add(it);
            }
          }
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              StatRow(children: [
                StatTile(label: 'Session ${asStr(d['session'])}', value: money(d['total_fee']), icon: Icons.account_balance, color: const Color(0xFF475569)),
                StatTile(label: 'Jama', value: money(d['total_paid']), icon: Icons.check_circle, color: statusColor('Paid')),
                StatTile(label: 'Ab tak baaki', value: money(d['total_due']), icon: Icons.pending_actions,
                    color: asNum(d['total_due']) > 0 ? statusColor('Absent') : statusColor('Paid')),
              ]),
              for (final e in monthly.entries) ...[
                SectionTitle('${e.key} (${money(e.value.first['amount'])}/mahina)'),
                GridView.count(
                  crossAxisCount: 4,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.3,
                  children: [for (final it in e.value) _monthTile(it)],
                ),
              ],
              if (oneTime.isNotEmpty) ...[
                const SectionTitle('Anya fees'),
                for (final f in oneTime)
                  AppCard(
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(asStr(f['fee_name']), style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(
                            'Fees ${money(f['amount'])}${asStr(f['due_date']).isNotEmpty ? '  •  Antim tithi ${fmtDate(f['due_date'])}' : ''}',
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
                          ),
                        ]),
                      ),
                      if (asNum(f['due']) <= 0)
                        const StatusChip('Paid')
                      else
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(money(f['due']), style: TextStyle(fontWeight: FontWeight.w800, color: statusColor('Absent'))),
                          Text(asBool(f['overdue']) ? 'Overdue' : 'Baaki', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                        ]),
                    ]),
                  ),
              ],
              SectionTitle('Receipts (${payments.length})'),
              if (payments.isEmpty) const EmptyView(text: 'Abhi tak koi fees jama nahi hui.', icon: Icons.receipt_long_outlined),
              for (final p in payments)
                AppCard(
                  onTap: () => go(context, ReceiptScreen(receiptNo: asStr(p['receipt_no']))),
                  child: Row(children: [
                    const Icon(Icons.receipt_long_rounded, color: Color(0xFF2563EB)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(asStr(p['fee_name'], 'Fee'), style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('${fmtDate(p['payment_date'])} • ${asStr(p['payment_mode'])} • ${asStr(p['receipt_no'])}',
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
                      ]),
                    ),
                    Text(money(p['paid_amount']), style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF16A34A))),
                    const Icon(Icons.chevron_right),
                  ]),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _monthTile(Map<String, dynamic> it) {
    final paid = asNum(it['due']) <= 0;
    final over = asBool(it['overdue']);
    final dueNow = asBool(it['is_due_now']);
    final Color border = paid
        ? const Color(0xFFBBF7D0)
        : (over ? const Color(0xFFFCA5A5) : (dueNow ? const Color(0xFFFCD34D) : const Color(0xFFE2E8F0)));
    final Color bg = paid ? const Color(0xFFF0FDF4) : (over ? const Color(0xFFFEF2F2) : Colors.white);
    final m = parseDate('${asStr(it['month'])}-01');
    final label = m == null ? asStr(it['month_label']) : '${monthNames[m.month - 1]} ${m.year % 100}';
    return Container(
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10), border: Border.all(color: border, width: 1.5)),
      alignment: Alignment.center,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        FittedBox(
          child: Text(paid ? '✓ Jama' : inr(asNum(it['due'])),
              style: TextStyle(fontSize: 11.5, color: paid ? const Color(0xFF16A34A) : (over ? const Color(0xFFB91C1C) : Colors.grey.shade700))),
        ),
      ]),
    );
  }
}
