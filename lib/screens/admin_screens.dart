import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../utils.dart';
import '../widgets.dart';
import 'common_screens.dart';
import 'staff_screens.dart';

/* ======================= Fees jama karna ======================= */

class FeeCollectScreen extends StatefulWidget {
  const FeeCollectScreen({super.key});

  @override
  State<FeeCollectScreen> createState() => _FeeCollectScreenState();
}

class _FeeCollectScreenState extends State<FeeCollectScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _results = [];
  bool _searching = false;

  Map<String, dynamic>? _student;
  List<Map<String, dynamic>> _types = [];
  int? _typeId;
  final _amount = TextEditingController();
  final _discount = TextEditingController(text: '0');
  final _fine = TextEditingController(text: '0');
  String _mode = 'Cash';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _doSearch('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _amount.dispose();
    _discount.dispose();
    _fine.dispose();
    super.dispose();
  }

  void _onSearch(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _doSearch(q));
  }

  Future<void> _doSearch(String q) async {
    setState(() => _searching = true);
    try {
      final r = asList(await Api.get('fee_students', {'q': q.trim()})).map(asMap).toList();
      if (mounted) setState(() => _results = r);
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _select(Map<String, dynamic> s) async {
    setState(() {
      _student = s;
      _types = [];
      _typeId = null;
      _amount.clear();
    });
    try {
      final t = asList(await Api.get('fee_types', {'student_id': s['id']})).map(asMap).toList();
      if (mounted) setState(() => _types = t);
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    }
  }

  num get _payable => asNum(_amount.text) - asNum(_discount.text) + asNum(_fine.text);

  Future<void> _collect() async {
    if (_student == null || _typeId == null) {
      toast(context, 'Fee type chunein.', error: true);
      return;
    }
    if (asNum(_amount.text) <= 0 || _payable <= 0) {
      toast(context, 'Sahi amount daalein.', error: true);
      return;
    }
    final ok = await confirmDialog(
      context,
      'Fees jama karein?',
      '${asStr(_student!['name'])}\nKul jama: ${money(_payable)} ($_mode)',
      okText: 'Jama karein',
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('fee_collect', {
        'student_id': _student!['id'],
        'fee_type_id': _typeId,
        'amount': _amount.text.trim(),
        'discount': _discount.text.trim(),
        'fine': _fine.text.trim(),
        'mode': _mode,
      }));
      if (!mounted) return;
      toast(context, 'Fees jama ho gayi. Receipt: ${asStr(r['receipt_no'])}');
      await go(context, ReceiptScreen(receiptNo: asStr(r['receipt_no']), admin: true, data: r));
      if (!mounted) return;
      // Agla student
      setState(() {
        _student = null;
        _types = [];
        _typeId = null;
        _amount.clear();
        _discount.text = '0';
        _fine.text = '0';
      });
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fees Jama Karein')),
      body: _student == null ? _searchView() : _formView(),
    );
  }

  Widget _searchView() {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: TextField(
          controller: _search,
          onChanged: _onSearch,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: 'Student khojein',
            hintText: 'Naam, admission no, roll no ya mobile',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searching ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))) : null,
          ),
        ),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            if (!_searching && _results.isEmpty) const EmptyView(text: 'Koi student nahi mila.', icon: Icons.person_search),
            for (final s in _results)
              AppCard(
                onTap: () => _select(s),
                child: Row(children: [
                  Avatar(asStr(s['name']), size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(asStr(s['name']), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${className(s)} • Roll ${asStr(s['roll_no'], '-')} • ${asStr(s['admission_no'])}',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right),
                ]),
              ),
          ],
        ),
      ),
    ]);
  }

  Widget _formView() {
    final s = _student!;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AppCard(
          child: Row(children: [
            Avatar(asStr(s['name']), size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(asStr(s['name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text('${className(s)} • Adm ${asStr(s['admission_no'])}', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
              ]),
            ),
            TextButton(onPressed: () => setState(() => _student = null), child: const Text('Badlein')),
          ]),
        ),
        const SectionTitle('Fee type chunein'),
        if (_types.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
        for (final t in _types)
          AppCard(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            onTap: () => setState(() {
              _typeId = asInt(t['id']);
              final due = asNum(t['due']);
              final amt = due > 0 ? due : asNum(t['amount']);
              _amount.text = inr(amt).replaceAll(',', '');
            }),
            child: Row(children: [
              Icon(_typeId == asInt(t['id']) ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(asStr(t['fee_name']), style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text('Fees ${money(t['amount'])}', style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
                  ]),
                ),
              ),
              if (asNum(t['due']) <= 0)
                const StatusChip('Paid')
              else
                Text('Baaki ${money(t['due'])}', style: TextStyle(color: statusColor('Absent'), fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(width: 6),
            ]),
          ),
        const SectionTitle('Amount'),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'Amount', prefixIcon: Icon(Icons.currency_rupee)),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _discount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Discount (−)'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _fine,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Fine (+)'),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in ['Cash', 'Online', 'Cheque', 'Bank Transfer'])
            ChoiceChip(label: Text(m), selected: _mode == m, onSelected: (_) => setState(() => _mode = m)),
        ]),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0xFFF0FDF4), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            const Expanded(child: Text('Kul jama hoga', style: TextStyle(fontWeight: FontWeight.w700))),
            Text(money(_payable), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF16A34A))),
          ]),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _busy ? null : _collect,
          icon: const Icon(Icons.check_circle),
          label: Text(_busy ? 'Jama ho raha hai...' : 'Fees Jama Karein'),
        ),
      ],
    );
  }
}

/* ======================= Fees report ======================= */

class FeeRecentScreen extends StatelessWidget {
  const FeeRecentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fees Report')),
      body: ApiView(
        load: () => Api.get('fee_recent'),
        builder: (context, data, reload) {
          final d = asMap(data);
          final list = asList(d['payments']).map(asMap).toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              StatRow(children: [
                StatTile(label: 'Aaj', value: money(d['today']), icon: Icons.today, color: const Color(0xFF16A34A)),
                StatTile(label: 'Is mahine', value: money(d['month']), icon: Icons.calendar_month, color: const Color(0xFF0D9488)),
                StatTile(label: 'Kul', value: money(d['total']), icon: Icons.account_balance, color: const Color(0xFF2563EB)),
              ]),
              const SectionTitle('Aakhri 50 payment'),
              if (list.isEmpty) const EmptyView(text: 'Abhi koi fees jama nahi hui.'),
              for (final p in list)
                AppCard(
                  onTap: () => go(context, ReceiptScreen(receiptNo: asStr(p['receipt_no']), admin: true)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(asStr(p['student_name']), style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('${className(p)} • ${asStr(p['fee_name'], 'Fee')}', style: TextStyle(color: Colors.grey.shade700, fontSize: 12.5)),
                        Text('${fmtDate(p['payment_date'])} • ${asStr(p['payment_mode'])}', style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
                      ]),
                    ),
                    Text(money(p['paid_amount']), style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF16A34A))),
                  ]),
                ),
            ],
          );
        },
      ),
    );
  }
}

/* ======================= Result publish ======================= */

class ResultsPublishScreen extends StatefulWidget {
  const ResultsPublishScreen({super.key});

  @override
  State<ResultsPublishScreen> createState() => _ResultsPublishScreenState();
}

class _ResultsPublishScreenState extends State<ResultsPublishScreen> {
  final _key = GlobalKey<ApiViewState>();
  final Set<String> _busy = {};

  Future<void> _toggle(Map<String, dynamic> g, bool publish) async {
    final k = '${g['exam_name']}|${g['class_id']}';
    if (publish) {
      final marked = asInt(g['students_marked']);
      final total = asInt(g['class_strength']);
      if (marked < total) {
        final ok = await confirmDialog(context, 'Abhi sabke marks nahi bhare',
            '$total mein se sirf $marked students ke marks bhare gaye hain. Phir bhi publish karein?',
            okText: 'Publish');
        if (!ok) return;
      }
    }
    setState(() => _busy.add(k));
    try {
      await Api.post('results_publish', {'exam_name': g['exam_name'], 'class_id': g['class_id'], 'publish': publish ? '1' : '0'});
      if (!mounted) return;
      toast(context, publish ? 'Result publish ho gaya. Students app mein dekh sakte hain.' : 'Result chhupa diya gaya.');
      await _key.currentState?.reload();
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(k));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Result Publish')),
      body: ApiView(
        key: _key,
        load: () => Api.get('results_groups'),
        builder: (context, data, reload) {
          final list = asList(data).map(asMap).toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Text('Publish karne par result student app aur website dono par dikhne lagta hai.',
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
              const SizedBox(height: 12),
              if (list.isEmpty) const EmptyView(text: 'Abhi koi exam nahi bana.', icon: Icons.emoji_events_outlined),
              for (final g in list)
                AppCard(
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(asStr(g['exam_name']), style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text('${className(g)} • ${asInt(g['subjects'])} subject • ${fmtDate(g['last_date'])}',
                            style: TextStyle(color: Colors.grey.shade700, fontSize: 12.5)),
                        const SizedBox(height: 4),
                        Text('Marks bhare: ${asInt(g['students_marked'])} / ${asInt(g['class_strength'])}',
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                        if (asBool(g['partly_published']))
                          const Text('Kuch subject hi publish hain', style: TextStyle(color: Color(0xFFD97706), fontSize: 12)),
                      ]),
                    ),
                    if (_busy.contains('${g['exam_name']}|${g['class_id']}'))
                      const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                    else
                      Switch(value: asBool(g['published']), onChanged: (v) => _toggle(g, v)),
                  ]),
                ),
            ],
          );
        },
      ),
    );
  }
}

/* ======================= Timetable manage ======================= */

class TimetableManageScreen extends StatefulWidget {
  const TimetableManageScreen({super.key});

  @override
  State<TimetableManageScreen> createState() => _TimetableManageScreenState();
}

class _TimetableManageScreenState extends State<TimetableManageScreen> {
  List<dynamic> _classes = [];
  int? _classId;
  int _version = 0;

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  Future<void> _loadClasses() async {
    try {
      final c = await ClassCache.get();
      if (!mounted) return;
      setState(() {
        _classes = c;
        if (_classId == null && c.isNotEmpty) _classId = asInt(asMap(c.first)['id']);
      });
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    }
  }

  Future<void> _delete(Map<String, dynamic> t) async {
    final ok = await confirmDialog(context, 'Period hatayein?',
        '${weekDaysHindi[asStr(t['day_of_week'])] ?? ''} ${fmtTime(t['start_time'])} — ${asStr(t['subject_name'], 'Period')}',
        okText: 'Hatayein');
    if (!ok) return;
    try {
      await Api.post('timetable_delete', {'id': t['id']});
      if (mounted) setState(() => _version++);
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Timetable')),
      floatingActionButton: _classId == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () async {
                final ok = await go<bool>(context, AddPeriodScreen(classId: _classId!, classes: _classes));
                if (ok == true) setState(() => _version++);
              },
              icon: const Icon(Icons.add),
              label: const Text('Period jodein'),
            ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: ClassDropdown(classes: _classes, value: _classId, onChanged: (v) => setState(() => _classId = v)),
        ),
        Expanded(
          child: _classId == null
              ? const EmptyView(text: 'Class chunein.')
              : ApiView(
                  key: ValueKey('tt-$_classId-$_version'),
                  load: () => Api.get('timetable_list', {'class_id': _classId}),
                  builder: (context, data, reload) {
                    final all = asList(data).map(asMap).toList();
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                      children: [
                        if (all.isEmpty) const EmptyView(text: 'Is class ka timetable khaali hai.', icon: Icons.schedule),
                        for (final day in weekDays)
                          if (all.any((t) => t['day_of_week'] == day)) ...[
                            SectionTitle(weekDaysHindi[day] ?? day),
                            for (final t in all.where((t) => t['day_of_week'] == day))
                              AppCard(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: Row(children: [
                                  SizedBox(
                                    width: 78,
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(fmtTime(t['start_time']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                                      Text(fmtTime(t['end_time']), style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                                    ]),
                                  ),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(asStr(t['subject_name'], 'Period'), style: const TextStyle(fontWeight: FontWeight.w700)),
                                      Text(
                                        [asStr(t['teacher_name']), asStr(t['room_no']).isEmpty ? '' : 'Room ${asStr(t['room_no'])}']
                                            .where((x) => x.isNotEmpty)
                                            .join(' • '),
                                        style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
                                      ),
                                    ]),
                                  ),
                                  InkWell(onTap: () => _delete(t), child: const Icon(Icons.delete_outline, color: Colors.red, size: 21)),
                                ]),
                              ),
                          ],
                      ],
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

class AddPeriodScreen extends StatefulWidget {
  const AddPeriodScreen({super.key, required this.classId, required this.classes});
  final int classId;
  final List<dynamic> classes;

  @override
  State<AddPeriodScreen> createState() => _AddPeriodScreenState();
}

class _AddPeriodScreenState extends State<AddPeriodScreen> {
  late int? _classId = widget.classId;
  String _day = 'Monday';
  TimeOfDay _start = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 9, minute: 40);
  List<dynamic> _subjects = [];
  List<dynamic> _teachers = [];
  int? _subjectId;
  int? _teacherId;
  final _room = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadSubjects();
    _loadTeachers();
  }

  Future<void> _loadSubjects() async {
    setState(() {
      _subjects = [];
      _subjectId = null;
    });
    if (_classId == null) return;
    try {
      final s = asList(await Api.get('subjects', {'class_id': _classId}));
      if (mounted) setState(() => _subjects = s);
    } catch (_) {}
  }

  Future<void> _loadTeachers() async {
    try {
      final t = asList(await Api.get('teachers'));
      if (mounted) setState(() => _teachers = t);
    } catch (_) {}
  }

  String _hm(TimeOfDay t) => '${two(t.hour)}:${two(t.minute)}';

  Future<void> _save() async {
    if (_classId == null) return;
    final s = _start.hour * 60 + _start.minute;
    final e = _end.hour * 60 + _end.minute;
    if (e <= s) {
      toast(context, 'Khatam ka time shuru ke baad hona chahiye.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await Api.post('timetable_add', {
        'class_id': _classId,
        'day_of_week': _day,
        'start_time': _hm(_start),
        'end_time': _hm(_end),
        'subject_id': _subjectId ?? 0,
        'teacher_id': _teacherId ?? 0,
        'room_no': _room.text.trim(),
      });
      if (!mounted) return;
      toast(context, 'Period jud gaya.');
      Navigator.pop(context, true);
    } catch (err) {
      if (mounted) toast(context, errText(err), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Naya Period')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClassDropdown(
            classes: widget.classes,
            value: _classId,
            onChanged: (v) {
              setState(() => _classId = v);
              _loadSubjects();
            },
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: _day,
            decoration: const InputDecoration(labelText: 'Din', prefixIcon: Icon(Icons.today)),
            items: [for (final d in weekDays) DropdownMenuItem(value: d, child: Text('${weekDaysHindi[d]} ($d)'))],
            onChanged: (v) => setState(() => _day = v ?? 'Monday'),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final t = await showTimePicker(context: context, initialTime: _start);
                  if (t != null) setState(() => _start = t);
                },
                icon: const Icon(Icons.schedule),
                label: Text('Shuru ${fmtTime(_hm(_start))}'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final t = await showTimePicker(context: context, initialTime: _end);
                  if (t != null) setState(() => _end = t);
                },
                icon: const Icon(Icons.schedule),
                label: Text('Khatam ${fmtTime(_hm(_end))}'),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          DropdownButtonFormField<int?>(
            value: _subjectId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Subject', prefixIcon: Icon(Icons.book_outlined)),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('— Koi nahi —')),
              for (final s in _subjects)
                DropdownMenuItem<int?>(value: asInt(asMap(s)['id']), child: Text(asStr(asMap(s)['subject_name']))),
            ],
            onChanged: (v) => setState(() => _subjectId = v),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<int?>(
            value: _teacherId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Teacher', prefixIcon: Icon(Icons.person_outline)),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('— Koi nahi —')),
              for (final t in _teachers)
                DropdownMenuItem<int?>(value: asInt(asMap(t)['id']), child: Text(asStr(asMap(t)['name']))),
            ],
            onChanged: (v) => setState(() => _teacherId = v),
          ),
          const SizedBox(height: 14),
          TextField(controller: _room, decoration: const InputDecoration(labelText: 'Room no (optional)', prefixIcon: Icon(Icons.meeting_room_outlined))),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: _busy ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(_busy ? 'Save ho raha hai...' : 'Period jodein'),
          ),
        ],
      ),
    );
  }
}
