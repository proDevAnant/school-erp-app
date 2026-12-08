import 'package:flutter/material.dart';

import '../api.dart';
import '../utils.dart';
import '../widgets.dart';

/// Classes ki list ek baar laakar yaad rakhte hain
class ClassCache {
  static List<dynamic>? _classes;
  static Future<List<dynamic>> get({bool force = false}) async {
    if (_classes != null && !force) return _classes!;
    _classes = asList(await Api.get('classes'));
    return _classes!;
  }
}

Future<DateTime?> pickDate(BuildContext context, DateTime initial, {DateTime? first, DateTime? last}) {
  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: first ?? DateTime(DateTime.now().year - 2),
    lastDate: last ?? DateTime(DateTime.now().year + 2),
  );
}

/* ======================= Attendance lagana (teacher + admin) ======================= */

class MarkAttendanceScreen extends StatefulWidget {
  const MarkAttendanceScreen({super.key, this.initialClassId});
  final int? initialClassId;

  @override
  State<MarkAttendanceScreen> createState() => _MarkAttendanceScreenState();
}

class _MarkAttendanceScreenState extends State<MarkAttendanceScreen> {
  static const _statuses = ['Present', 'Absent', 'Late', 'Half-Day'];
  static const _short = {'Present': 'P', 'Absent': 'A', 'Late': 'L', 'Half-Day': 'H'};

  List<dynamic> _classes = [];
  int? _classId;
  DateTime _date = DateTime.now();
  List<Map<String, dynamic>> _students = [];
  final Map<int, String> _status = {};
  int _alreadyMarked = 0;
  bool _loading = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _classId = widget.initialClassId;
    _init();
  }

  Future<void> _init() async {
    try {
      final c = await ClassCache.get();
      if (!mounted) return;
      setState(() => _classes = c);
      if (_classId != null) await _loadStudents();
    } catch (e) {
      if (mounted) setState(() => _error = errText(e));
    }
  }

  Future<void> _loadStudents() async {
    if (_classId == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = asMap(await Api.get('attendance_get', {'class_id': _classId, 'date': ymd(_date)}));
      final list = asList(d['students']).map(asMap).toList();
      _status.clear();
      for (final s in list) {
        final st = asStr(s['status']);
        _status[asInt(s['id'])] = st.isEmpty ? 'Present' : st;
      }
      if (!mounted) return;
      setState(() {
        _students = list;
        _alreadyMarked = asInt(d['marked']);
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = errText(e);
          _loading = false;
        });
      }
    }
  }

  Future<void> _save() async {
    if (_students.isEmpty || _classId == null) return;
    setState(() => _saving = true);
    try {
      final r = asMap(await Api.post('attendance_save', {
        'class_id': _classId,
        'date': ymd(_date),
        'statuses': {for (final e in _status.entries) '${e.key}': e.value},
      }));
      if (!mounted) return;
      toast(context, '${asInt(r['saved'])} students ki attendance save ho gayi.');
      setState(() => _alreadyMarked = asInt(r['saved']));
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  int _count(String s) => _status.values.where((v) => v == s).length;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Attendance lagayein')),
      bottomNavigationBar: _students.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save_rounded),
                  label: Text(_saving ? 'Save ho raha hai...' : 'Attendance Save karein (${_students.length})'),
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClassDropdown(
            classes: _classes,
            value: _classId,
            onChanged: (v) {
              setState(() {
                _classId = v;
                _students = [];
              });
              _loadStudents();
            },
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final d = await pickDate(context, _date, last: DateTime.now());
              if (d == null) return;
              setState(() => _date = d);
              _loadStudents();
            },
            icon: const Icon(Icons.calendar_today),
            label: Text('Tareekh: ${fmtDate(ymd(_date))}'),
          ),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 16), child: ErrorBox(message: _error!, onRetry: _loadStudents)),
          if (_loading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
          if (!_loading && _classId == null && _error == null)
            const EmptyView(text: 'Upar se class chunein.', icon: Icons.class_outlined),
          if (!_loading && _classId != null && _students.isEmpty && _error == null)
            const EmptyView(text: 'Is class mein koi active student nahi hai.', icon: Icons.groups_outlined),
          if (!_loading && _students.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _alreadyMarked > 0 ? const Color(0xFFF0FDF4) : const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _alreadyMarked > 0
                    ? 'Is din ki attendance pehle lag chuki hai. Badlav karke dobara Save kar sakte hain.'
                    : 'Abhi attendance nahi lagi. Sabko Present maana gaya hai — jo nahi aaye unhe A karein.',
                style: const TextStyle(fontSize: 13),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in _statuses) StatusChip('$s ${_count(s)}', color: statusColor(s)),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              TextButton(
                onPressed: () => setState(() {
                  for (final k in _status.keys.toList()) {
                    _status[k] = 'Present';
                  }
                }),
                child: const Text('Sab Present'),
              ),
              TextButton(
                onPressed: () => setState(() {
                  for (final k in _status.keys.toList()) {
                    _status[k] = 'Absent';
                  }
                }),
                child: const Text('Sab Absent'),
              ),
            ]),
            for (final s in _students) _studentRow(s),
          ],
        ],
      ),
    );
  }

  Widget _studentRow(Map<String, dynamic> s) {
    final id = asInt(s['id']);
    final cur = _status[id] ?? 'Present';
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        SizedBox(
          width: 34,
          child: Text(asStr(s['roll_no'], '-'), style: TextStyle(fontWeight: FontWeight.w800, color: Colors.grey.shade700)),
        ),
        Expanded(child: Text(asStr(s['name']), style: const TextStyle(fontWeight: FontWeight.w600))),
        for (final st in _statuses)
          Padding(
            padding: const EdgeInsets.only(left: 5),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => setState(() => _status[id] = st),
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: cur == st ? statusColor(st) : Colors.white,
                  border: Border.all(color: statusColor(st)),
                ),
                child: Text(_short[st]!, style: TextStyle(fontWeight: FontWeight.w800, color: cur == st ? Colors.white : statusColor(st))),
              ),
            ),
          ),
      ]),
    );
  }
}

/* ======================= Homework (teacher + admin) ======================= */

class HomeworkManageScreen extends StatefulWidget {
  const HomeworkManageScreen({super.key});

  @override
  State<HomeworkManageScreen> createState() => _HomeworkManageScreenState();
}

class _HomeworkManageScreenState extends State<HomeworkManageScreen> {
  final _key = GlobalKey<ApiViewState>();

  Future<void> _delete(Map<String, dynamic> h) async {
    final ok = await confirmDialog(context, 'Homework hatayein?', asStr(h['title']), okText: 'Hatayein');
    if (!ok) return;
    try {
      await Api.post('homework_delete', {'id': h['id']});
      if (!mounted) return;
      toast(context, 'Homework hata diya.');
      _key.currentState?.reload();
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Homework')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final ok = await go<bool>(context, const AddHomeworkScreen());
          if (ok == true) _key.currentState?.reload();
        },
        icon: const Icon(Icons.add),
        label: const Text('Homework dein'),
      ),
      body: ApiView(
        key: _key,
        load: () => Api.get('homework_list'),
        builder: (context, data, reload) {
          final list = asList(data).map(asMap).toList();
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            children: [
              if (list.isEmpty) const EmptyView(text: 'Abhi koi homework nahi diya gaya.', icon: Icons.menu_book_outlined),
              for (final h in list)
                AppCard(
                  onTap: () => go(context, HomeworkSubmissionsScreen(homeworkId: asInt(h['id']))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(asStr(h['title']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                      if (Api.isAdmin || asInt(h['assigned_by']) == Api.userId)
                        InkWell(onTap: () => _delete(h), child: const Icon(Icons.delete_outline, color: Colors.red, size: 21)),
                    ]),
                    const SizedBox(height: 4),
                    Text([className(h), asStr(h['subject_name'])].where((x) => x.isNotEmpty).join(' • '),
                        style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                    if (Api.isAdmin && asStr(h['teacher_name']).isNotEmpty)
                      Text('Teacher: ${asStr(h['teacher_name'])}', style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
                    const SizedBox(height: 8),
                    Row(children: [
                      Icon(Icons.event, size: 15, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Expanded(child: Text('Due: ${fmtDate(h['due_date'])}', style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5))),
                      StatusChip('Jama ${asInt(h['submissions'])}/${asInt(h['class_strength'])}', color: const Color(0xFF7C3AED)),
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

class AddHomeworkScreen extends StatefulWidget {
  const AddHomeworkScreen({super.key});

  @override
  State<AddHomeworkScreen> createState() => _AddHomeworkScreenState();
}

class _AddHomeworkScreenState extends State<AddHomeworkScreen> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  List<dynamic> _classes = [];
  List<dynamic> _subjects = [];
  int? _classId;
  int? _subjectId;
  DateTime _due = DateTime.now().add(const Duration(days: 1));
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  Future<void> _loadClasses() async {
    try {
      final c = await ClassCache.get();
      if (mounted) setState(() => _classes = c);
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    }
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

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _classId == null) {
      toast(context, 'Title aur class zaroori hai.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await Api.post('homework_add', {
        'title': _title.text.trim(),
        'description': _desc.text.trim(),
        'class_id': _classId,
        'subject_id': _subjectId ?? 0,
        'due_date': ymd(_due),
      });
      if (!mounted) return;
      toast(context, 'Homework de diya gaya.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Naya Homework')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClassDropdown(
            classes: _classes,
            value: _classId,
            onChanged: (v) {
              setState(() => _classId = v);
              _loadSubjects();
            },
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<int?>(
            value: _subjectId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Subject (optional)', prefixIcon: Icon(Icons.book_outlined)),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('— Koi bhi —')),
              for (final s in _subjects)
                DropdownMenuItem<int?>(value: asInt(asMap(s)['id']), child: Text(asStr(asMap(s)['subject_name']))),
            ],
            onChanged: (v) => setState(() => _subjectId = v),
          ),
          const SizedBox(height: 14),
          TextField(controller: _title, decoration: const InputDecoration(labelText: 'Title (jaise: Chapter 3 ke prashn)')),
          const SizedBox(height: 14),
          TextField(
            controller: _desc,
            minLines: 4,
            maxLines: 10,
            decoration: const InputDecoration(labelText: 'Vivaran / prashn', alignLabelWithHint: true),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () async {
              final d = await pickDate(context, _due, first: DateTime.now().subtract(const Duration(days: 30)));
              if (d != null) setState(() => _due = d);
            },
            icon: const Icon(Icons.event),
            label: Text('Jama karne ki tareekh: ${fmtDate(ymd(_due))}'),
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: _busy ? null : _save,
            icon: const Icon(Icons.send),
            label: Text(_busy ? 'Save ho raha hai...' : 'Homework dein'),
          ),
        ],
      ),
    );
  }
}

class HomeworkSubmissionsScreen extends StatelessWidget {
  const HomeworkSubmissionsScreen({super.key, required this.homeworkId});
  final int homeworkId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Jama kiye gaye homework')),
      body: ApiView(
        load: () => Api.get('homework_submissions', {'homework_id': homeworkId}),
        builder: (context, data, reload) {
          final d = asMap(data);
          final list = asList(d['students']).map(asMap).toList();
          final done = list.where((s) => asStr(s['status']).isNotEmpty).length;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(asStr(d['title']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text('Due: ${fmtDate(d['due_date'])}   •   Jama: $done / ${list.length}', style: TextStyle(color: Colors.grey.shade700)),
                ]),
              ),
              for (final s in list)
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Text('${asStr(s['roll_no'], '-')}.  ${asStr(s['name'])}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      StatusChip(asStr(s['status']).isEmpty ? 'Pending' : asStr(s['status'])),
                    ]),
                    if (asStr(s['remarks']).isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(asStr(s['remarks']), style: TextStyle(color: Colors.grey.shade800)),
                      const SizedBox(height: 4),
                      Text(fmtDate(s['submitted_at']), style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
                    ],
                  ]),
                ),
            ],
          );
        },
      ),
    );
  }
}

/* ======================= Exams & marks (teacher + admin) ======================= */

class ExamsScreen extends StatefulWidget {
  const ExamsScreen({super.key});

  @override
  State<ExamsScreen> createState() => _ExamsScreenState();
}

class _ExamsScreenState extends State<ExamsScreen> {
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
      if (mounted) setState(() => _classes = c);
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    }
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    final ok = await confirmDialog(context, 'Exam hatayein?',
        '${asStr(e['exam_name'])} — ${asStr(e['subject_name'], 'General')}\nIske saare marks bhi hat jayenge.',
        okText: 'Hatayein');
    if (!ok) return;
    try {
      await Api.post('exam_delete', {'id': e['id']});
      if (!mounted) return;
      toast(context, 'Exam hata diya.');
      setState(() => _version++);
    } catch (err) {
      if (mounted) toast(context, errText(err), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Exam & Marks')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final ok = await go<bool>(context, CreateExamScreen(initialClassId: _classId));
          if (ok == true) setState(() => _version++);
        },
        icon: const Icon(Icons.add),
        label: const Text('Naya exam'),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: ClassDropdown(
            classes: _classes,
            value: _classId,
            allowAll: true,
            label: 'Class se filter',
            onChanged: (v) => setState(() => _classId = v),
          ),
        ),
        Expanded(
          child: ApiView(
            key: ValueKey('exams-$_classId-$_version'),
            load: () => Api.get('exams_list', {if (_classId != null) 'class_id': _classId}),
            builder: (context, data, reload) {
              final list = asList(data).map(asMap).toList();
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                children: [
                  if (list.isEmpty) const EmptyView(text: 'Koi exam nahi mila. "Naya exam" se banayein.', icon: Icons.edit_note),
                  for (final e in list)
                    AppCard(
                      onTap: () async {
                        await go(context, MarksEntryScreen(examId: asInt(e['id'])));
                        reload();
                      },
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text(asStr(e['exam_name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                          StatusChip(asBool(e['is_published']) ? 'Published' : 'Draft'),
                          if (asBool(e['can_delete']))
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: InkWell(onTap: () => _delete(e), child: const Icon(Icons.delete_outline, color: Colors.red, size: 21)),
                            ),
                        ]),
                        const SizedBox(height: 4),
                        Text('${className(e)} • ${asStr(e['subject_name'], 'General')} • ${fmtDate(e['exam_date'])}',
                            style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                        const SizedBox(height: 8),
                        Row(children: [
                          Text('Poorn ank ${asInt(e['full_marks'])}  •  Pass ${asInt(e['pass_marks'])}',
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
                          const Spacer(),
                          StatusChip('Marks ${asInt(e['entered'])}/${asInt(e['class_strength'])}',
                              color: asInt(e['entered']) >= asInt(e['class_strength']) && asInt(e['class_strength']) > 0
                                  ? statusColor('Pass')
                                  : const Color(0xFFD97706)),
                        ]),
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

class CreateExamScreen extends StatefulWidget {
  const CreateExamScreen({super.key, this.initialClassId});
  final int? initialClassId;

  @override
  State<CreateExamScreen> createState() => _CreateExamScreenState();
}

class _CreateExamScreenState extends State<CreateExamScreen> {
  final _name = TextEditingController();
  final _full = TextEditingController(text: '100');
  final _pass = TextEditingController(text: '33');
  List<dynamic> _classes = [];
  List<dynamic> _subjects = [];
  int? _classId;
  int? _subjectId;
  bool _all = true;
  DateTime _date = DateTime.now();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _classId = widget.initialClassId;
    _loadClasses();
    if (_classId != null) _loadSubjects();
  }

  Future<void> _loadClasses() async {
    try {
      final c = await ClassCache.get();
      if (mounted) setState(() => _classes = c);
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    }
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

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _classId == null) {
      toast(context, 'Exam ka naam aur class zaroori hai.', error: true);
      return;
    }
    if (!_all && _subjectId == null && _subjects.isNotEmpty) {
      toast(context, 'Subject chunein, ya "Sabhi subjects" on karein.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = asMap(await Api.post('exam_create', {
        'exam_name': _name.text.trim(),
        'class_id': _classId,
        'subject_id': _subjectId ?? 0,
        'exam_date': ymd(_date),
        'full_marks': _full.text.trim(),
        'pass_marks': _pass.text.trim(),
        'all_subjects': _all ? '1' : '0',
      }));
      if (!mounted) return;
      final n = asInt(r['created']);
      toast(context, n > 0 ? '$n subject ke liye exam ban gaya. Ab marks bharein.' : 'Ye exam pehle se bana hua hai.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const suggestions = ['Unit Test 1', 'Unit Test 2', 'Quarterly', 'Half Yearly Examination', 'Pre-Board', 'Annual Examination'];
    return Scaffold(
      appBar: AppBar(title: const Text('Naya Exam')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Exam ka naam')),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final s in suggestions)
              ActionChip(label: Text(s, style: const TextStyle(fontSize: 12)), onPressed: () => setState(() => _name.text = s)),
          ]),
          const SizedBox(height: 14),
          ClassDropdown(
            classes: _classes,
            value: _classId,
            onChanged: (v) {
              setState(() => _classId = v);
              _loadSubjects();
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Class ke sabhi subjects ke liye'),
            subtitle: const Text('Har subject ka alag paper ban jayega'),
            value: _all,
            onChanged: (v) => setState(() => _all = v),
          ),
          if (!_all) ...[
            DropdownButtonFormField<int?>(
              value: _subjectId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Subject', prefixIcon: Icon(Icons.book_outlined)),
              items: [
                for (final s in _subjects)
                  DropdownMenuItem<int?>(value: asInt(asMap(s)['id']), child: Text(asStr(asMap(s)['subject_name']))),
              ],
              onChanged: (v) => setState(() => _subjectId = v),
            ),
            const SizedBox(height: 14),
          ],
          Row(children: [
            Expanded(
              child: TextField(controller: _full, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Poorn ank')),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(controller: _pass, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Pass ank')),
            ),
          ]),
          if (_all)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Jin subjects mein ank pehle se set hain, unme wahi lagenge.', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
            ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () async {
              final d = await pickDate(context, _date);
              if (d != null) setState(() => _date = d);
            },
            icon: const Icon(Icons.event),
            label: Text('Exam ki tareekh: ${fmtDate(ymd(_date))}'),
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: _busy ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(_busy ? 'Ban raha hai...' : 'Exam banayein'),
          ),
        ],
      ),
    );
  }
}

class MarksEntryScreen extends StatefulWidget {
  const MarksEntryScreen({super.key, required this.examId});
  final int examId;

  @override
  State<MarksEntryScreen> createState() => _MarksEntryScreenState();
}

class _MarksEntryScreenState extends State<MarksEntryScreen> {
  Map<String, dynamic> _exam = {};
  List<Map<String, dynamic>> _students = [];
  final Map<int, TextEditingController> _marks = {};
  final Map<int, TextEditingController> _remarks = {};
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _marks.values) {
      c.dispose();
    }
    for (final c in _remarks.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _fmt(dynamic v) {
    if (v == null) return '';
    final x = asNum(v);
    return x == x.roundToDouble() ? x.toInt().toString() : x.toString();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = asMap(await Api.get('exam_marks', {'exam_id': widget.examId}));
      final list = asList(d['students']).map(asMap).toList();
      for (final s in list) {
        final id = asInt(s['id']);
        _marks.putIfAbsent(id, () => TextEditingController()).text = _fmt(s['marks']);
        _remarks.putIfAbsent(id, () => TextEditingController()).text = asStr(s['remarks']);
      }
      if (!mounted) return;
      setState(() {
        _exam = asMap(d['exam']);
        _students = list;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = errText(e);
          _loading = false;
        });
      }
    }
  }

  int get _full => asInt(_exam['full_marks']);

  String? _invalid(String t) {
    if (t.trim().isEmpty) return null;
    final v = num.tryParse(t.trim());
    if (v == null) return 'Sirf number';
    if (v < 0 || v > _full) return '0-$_full';
    return null;
  }

  Future<void> _save() async {
    for (final c in _marks.values) {
      if (_invalid(c.text) != null) {
        toast(context, 'Kuch ank galat hain (0 se $_full ke beech hone chahiye).', error: true);
        return;
      }
    }
    setState(() => _saving = true);
    try {
      final r = asMap(await Api.post('exam_save_marks', {
        'exam_id': widget.examId,
        'marks': {for (final e in _marks.entries) '${e.key}': e.value.text.trim()},
        'remarks': {for (final e in _remarks.entries) '${e.key}': e.value.text.trim()},
      }));
      if (!mounted) return;
      final skipped = asInt(r['skipped']);
      toast(context, skipped > 0 ? '${asInt(r['saved'])} save hue, $skipped galat ank chhod diye.' : '${asInt(r['saved'])} students ke marks save ho gaye.',
          error: skipped > 0);
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Marks bharein')),
      bottomNavigationBar: _students.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save_rounded),
                  label: Text(_saving ? 'Save ho raha hai...' : 'Marks Save karein'),
                ),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorBox(message: _error!, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    AppCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(asStr(_exam['exam_name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        const SizedBox(height: 4),
                        Text('${asStr(_exam['class_name'])} • ${asStr(_exam['subject_name'])} • ${fmtDate(_exam['exam_date'])}',
                            style: TextStyle(color: Colors.grey.shade700)),
                        const SizedBox(height: 4),
                        Text('Poorn ank $_full  •  Pass ank ${asInt(_exam['pass_marks'])}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        if (asBool(_exam['is_published']))
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: Text('Ye result publish ho chuka hai — badlav turant students ko dikhenge.',
                                style: TextStyle(color: Color(0xFFB45309), fontSize: 12.5)),
                          ),
                      ]),
                    ),
                    if (_students.isEmpty) const EmptyView(text: 'Is class mein koi active student nahi hai.'),
                    for (final s in _students) _row(s),
                    Text('Khaali chhodne par us student ke marks hat jayenge.', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                  ],
                ),
    );
  }

  Widget _row(Map<String, dynamic> s) {
    final id = asInt(s['id']);
    final mc = _marks[id]!;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(children: [
        Row(children: [
          SizedBox(width: 34, child: Text(asStr(s['roll_no'], '-'), style: TextStyle(fontWeight: FontWeight.w800, color: Colors.grey.shade700))),
          Expanded(child: Text(asStr(s['name']), style: const TextStyle(fontWeight: FontWeight.w600))),
          SizedBox(
            width: 92,
            child: TextField(
              controller: mc,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.center,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                hintText: '/$_full',
                errorText: _invalid(mc.text),
                errorStyle: const TextStyle(fontSize: 10),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        TextField(
          controller: _remarks[id],
          style: const TextStyle(fontSize: 13),
          decoration: const InputDecoration(isDense: true, hintText: 'Remark (optional)', border: UnderlineInputBorder(), filled: false),
        ),
      ]),
    );
  }
}
