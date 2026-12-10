import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../utils.dart';
import '../widgets.dart';
import 'common_screens.dart';
import 'staff_screens.dart';

/* ======================= Fees jama karna (counter) ======================= */

class FeeCollectScreen extends StatefulWidget {
  const FeeCollectScreen({super.key, this.initialStudentId});
  final int? initialStudentId;

  @override
  State<FeeCollectScreen> createState() => _FeeCollectScreenState();
}

class _FeeCollectScreenState extends State<FeeCollectScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _results = [];
  bool _searching = false;

  int? _studentId;
  Map<String, dynamic>? _dues;
  bool _loadingDues = false;
  final Set<String> _picked = {};
  final Map<String, num> _custom = {};
  final _discount = TextEditingController(text: '0');
  final _fine = TextEditingController(text: '0');
  final _ref = TextEditingController();
  final _remarks = TextEditingController();
  String _mode = 'Cash';
  bool _busy = false;

  static const _modes = {'Cash': 'Cash', 'Online': 'Online / UPI', 'Cheque': 'Cheque', 'Bank Transfer': 'Bank'};

  @override
  void initState() {
    super.initState();
    if (widget.initialStudentId != null) {
      _openStudent(widget.initialStudentId!);
    } else {
      _doSearch('');
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in [_search, _discount, _fine, _ref, _remarks]) {
      c.dispose();
    }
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

  Future<void> _openStudent(int id) async {
    setState(() {
      _studentId = id;
      _dues = null;
      _loadingDues = true;
      _picked.clear();
      _custom.clear();
    });
    try {
      final d = asMap(await Api.get('fee_dues', {'student_id': id}));
      if (mounted) setState(() => _dues = d);
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    } finally {
      if (mounted) setState(() => _loadingDues = false);
    }
  }

  List<Map<String, dynamic>> get _items => asList(_dues?['items']).map(asMap).toList();

  num _amountFor(Map<String, dynamic> it) => _custom[asStr(it['key'])] ?? asNum(it['due']);

  num get _subtotal {
    num s = 0;
    for (final it in _items) {
      if (_picked.contains(asStr(it['key']))) s += _amountFor(it);
    }
    return s;
  }

  num get _payable => _subtotal - asNum(_discount.text) + asNum(_fine.text);

  void _pickDue() {
    setState(() {
      _picked.clear();
      for (final it in _items) {
        if (asBool(it['is_due_now']) && asNum(it['due']) > 0) _picked.add(asStr(it['key']));
      }
    });
  }

  Future<void> _editAmount(Map<String, dynamic> it) async {
    final ctrl = TextEditingController(text: inr(_amountFor(it)).replaceAll(',', ''));
    final due = asNum(it['due']);
    final v = await showDialog<num>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(asStr(it['label'])),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'Kitna jama karna hai (baaki ${money(due)})'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, num.tryParse(ctrl.text.trim())), child: const Text('OK')),
        ],
      ),
    );
    if (v == null) return;
    if (v <= 0 || v > due) {
      if (mounted) toast(context, 'Amount 0 se zyada aur ${money(due)} tak hona chahiye.', error: true);
      return;
    }
    setState(() {
      _custom[asStr(it['key'])] = v;
      _picked.add(asStr(it['key']));
    });
  }

  Future<void> _collect() async {
    if (_picked.isEmpty || _studentId == null) {
      toast(context, 'Pehle fees chunein.', error: true);
      return;
    }
    if (asNum(_discount.text) > _subtotal) {
      toast(context, 'Discount fees se zyada nahi ho sakta.', error: true);
      return;
    }
    final st = asMap(_dues?['student']);
    final ok = await confirmDialog(
      context,
      'Fees jama karein?',
      '${asStr(st['name'])}\n${_picked.length} fees • Kul jama: ${money(_payable)} (${_modes[_mode]})',
      okText: 'Jama karein',
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      final items = <Map<String, dynamic>>[];
      for (final it in _items) {
        if (!_picked.contains(asStr(it['key']))) continue;
        items.add({'fee_type_id': it['fee_type_id'], 'month': it['month'], 'amount': _amountFor(it)});
      }
      final r = asMap(await Api.post('fee_collect', {
        'student_id': _studentId,
        'items': items,
        'discount': _discount.text.trim(),
        'fine': _fine.text.trim(),
        'mode': _mode,
        'txn_ref': _mode == 'Cash' ? '' : _ref.text.trim(),
        'remarks': _remarks.text.trim(),
      }));
      if (!mounted) return;
      _discount.text = '0';
      _fine.text = '0';
      _ref.clear();
      _remarks.clear();
      await go(context, ReceiptScreen(receiptNo: asStr(r['receipt_no']), admin: true, data: r));
      if (!mounted) return;
      await _openStudent(_studentId!);
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inStudent = _studentId != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fees Jama Karein'),
        actions: [
          if (inStudent)
            TextButton.icon(
              onPressed: () => setState(() {
                _studentId = null;
                _dues = null;
                _picked.clear();
              }),
              icon: const Icon(Icons.person_search, color: Colors.white),
              label: const Text('Naya student', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      bottomNavigationBar: inStudent && _dues != null ? _payBar() : null,
      body: !inStudent ? _searchView() : (_loadingDues && _dues == null ? const Center(child: CircularProgressIndicator()) : _duesView()),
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
            suffixIcon: _searching
                ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
                : null,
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
                onTap: () => _openStudent(asInt(s['id'])),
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

  Widget _duesView() {
    final d = _dues;
    if (d == null) return ErrorBox(message: 'Fees ki jaankari nahi mili.', onRetry: () => _openStudent(_studentId!));
    final st = asMap(d['student']);
    final monthly = <String, List<Map<String, dynamic>>>{};
    final oneTime = <Map<String, dynamic>>[];
    for (final it in _items) {
      if (asStr(it['frequency']) == 'monthly') {
        monthly.putIfAbsent(asStr(it['fee_name']), () => []).add(it);
      } else {
        oneTime.add(it);
      }
    }
    final history = asList(d['history']).map(asMap).toList();
    return RefreshIndicator(
      onRefresh: () => _openStudent(_studentId!),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Avatar(asStr(st['name']), size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(asStr(st['name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    Text('${asStr(st['class_name'])} • Roll ${asStr(st['roll_no'], '-')} • ${asStr(st['admission_no'])}',
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
                    if (asStr(st['father_name']).isNotEmpty)
                      Text('Pita: ${asStr(st['father_name'])}', style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
                  ]),
                ),
                if (asStr(st['phone']).isNotEmpty)
                  IconButton(onPressed: () => callPhone(context, asStr(st['phone'])), icon: const Icon(Icons.call, color: Color(0xFF16A34A))),
              ]),
              const SizedBox(height: 12),
              StatRow(children: [
                _mini('Session ${asStr(d['session'])}', money(d['total_fee']), const Color(0xFF475569)),
                _mini('Jama', money(d['total_paid']), const Color(0xFF16A34A)),
                _mini('Ab tak baaki', money(d['due_now']), const Color(0xFFDC2626)),
              ]),
            ]),
          ),
          Row(children: [
            const Expanded(child: Text('Fees chunein', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
            TextButton(onPressed: _pickDue, child: const Text('Ab tak ki sab')),
            TextButton(onPressed: () => setState(_picked.clear), child: const Text('Hatayein')),
          ]),
          Wrap(spacing: 12, runSpacing: 4, children: [
            _legend(const Color(0xFFDC2626), 'Overdue'),
            _legend(const Color(0xFFF59E0B), 'Due'),
            _legend(const Color(0xFFCBD5E1), 'Aage ka'),
            _legend(const Color(0xFF16A34A), 'Jama'),
          ]),
          const SizedBox(height: 8),
          if (_items.isEmpty) const EmptyView(text: 'Is class ke liye fee structure nahi bana. Website par Fee Structure mein fees jodein.'),
          for (final e in monthly.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 6),
              child: Text('${e.key}  (${money(e.value.first['amount'])}/mahina)', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.25,
              children: [for (final it in e.value) _monthTile(it)],
            ),
          ],
          if (oneTime.isNotEmpty) ...[
            const Padding(padding: EdgeInsets.only(top: 14, bottom: 6), child: Text('Anya fees', style: TextStyle(fontWeight: FontWeight.w700))),
            for (final it in oneTime) _oneTimeRow(it),
          ],
          if (history.isNotEmpty) ...[
            const SectionTitle('Pichhli receipts'),
            for (final h in history)
              AppCard(
                onTap: () => go(context, ReceiptScreen(receiptNo: asStr(h['receipt_no']), admin: true)),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${asStr(h['receipt_no'])} • ${fmtDate(h['payment_date'])}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      if (asStr(h['summary']).isNotEmpty) Text(asStr(h['summary']), style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                    ]),
                  ),
                  Text(money(h['paid_amount']), style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF16A34A))),
                ]),
              ),
          ],
          const SectionTitle('Bhugtan'),
          AppCard(
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _discount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(labelText: 'Discount (−)', isDense: true),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _fine,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(labelText: 'Late fine (+)', isDense: true),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in _modes.entries)
                  ChoiceChip(label: Text(m.value), selected: _mode == m.key, onSelected: (_) => setState(() => _mode = m.key)),
              ]),
              if (_mode != 'Cash') ...[
                const SizedBox(height: 12),
                TextField(controller: _ref, decoration: const InputDecoration(labelText: 'UPI / Cheque / Txn no.', isDense: true)),
              ],
              const SizedBox(height: 12),
              TextField(controller: _remarks, decoration: const InputDecoration(labelText: 'Remark (optional)', isDense: true)),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _mini(String label, String value, Color c) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(color: c.withAlpha(18), borderRadius: BorderRadius.circular(10)),
      child: Column(children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
        const SizedBox(height: 2),
        FittedBox(child: Text(value, style: TextStyle(fontWeight: FontWeight.w800, color: c))),
      ]),
    );
  }

  Widget _legend(Color c, String t) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 11, height: 11, decoration: BoxDecoration(border: Border.all(color: c, width: 2), borderRadius: BorderRadius.circular(3))),
      const SizedBox(width: 4),
      Text(t, style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700)),
    ]);
  }

  Widget _monthTile(Map<String, dynamic> it) {
    final key = asStr(it['key']);
    final paid = asNum(it['due']) <= 0;
    final sel = _picked.contains(key);
    final primary = Theme.of(context).colorScheme.primary;
    Color border = const Color(0xFFCBD5E1);
    Color bg = Colors.white;
    if (paid) {
      border = const Color(0xFFBBF7D0);
      bg = const Color(0xFFF0FDF4);
    } else if (asBool(it['overdue'])) {
      border = const Color(0xFFDC2626);
      bg = const Color(0xFFFEF2F2);
    } else if (asBool(it['is_due_now'])) {
      border = const Color(0xFFF59E0B);
    }
    if (sel) {
      border = primary;
      bg = primary;
    }
    final m = parseDate('${asStr(it['month'])}-01');
    final label = m == null ? asStr(it['month_label']) : '${monthNames[m.month - 1]} ${m.year % 100}';
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: paid
          ? null
          : () => setState(() {
                if (!_picked.remove(key)) _picked.add(key);
              }),
      onLongPress: paid ? null : () => _editAmount(it),
      child: Container(
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10), border: Border.all(color: border, width: 1.5)),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: sel ? Colors.white : Colors.black87)),
          FittedBox(
            child: Text(
              paid ? '✓ Jama' : inr(_amountFor(it)),
              style: TextStyle(fontSize: 11.5, color: sel ? Colors.white70 : (paid ? const Color(0xFF16A34A) : Colors.grey.shade700)),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _oneTimeRow(Map<String, dynamic> it) {
    final key = asStr(it['key']);
    final paid = asNum(it['due']) <= 0;
    final sel = _picked.contains(key);
    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
      onTap: paid
          ? null
          : () => setState(() {
                if (!_picked.remove(key)) _picked.add(key);
              }),
      child: Row(children: [
        paid
            ? const Padding(padding: EdgeInsets.all(12), child: Icon(Icons.check_circle, color: Color(0xFF16A34A)))
            : Checkbox(
                value: sel,
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _picked.add(key);
                  } else {
                    _picked.remove(key);
                  }
                }),
              ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(asStr(it['fee_name']), style: TextStyle(fontWeight: FontWeight.w700, color: paid ? Colors.grey : Colors.black87)),
              Text(
                'Fees ${money(it['amount'])}${asNum(it['paid']) > 0 ? ' • Jama ${money(it['paid'])}' : ''}${asStr(it['due_date']).isNotEmpty ? ' • ${fmtDate(it['due_date'])}' : ''}',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
            ]),
          ),
        ),
        if (paid)
          const StatusChip('Jama')
        else
          InkWell(
            onTap: () => _editAmount(it),
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(money(_amountFor(it)),
                  style: TextStyle(fontWeight: FontWeight.w800, color: asBool(it['overdue']) ? statusColor('Absent') : Colors.black87)),
              Text('badlein ✎', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            ]),
          ),
      ]),
    );
  }

  Widget _payBar() {
    final n = _picked.length;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 8)]),
        child: Row(children: [
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$n fees chuni', style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(money(_payable < 0 ? 0 : _payable), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: Color(0xFF16A34A))),
              ),
            ]),
          ),
          FilledButton.icon(
            onPressed: (_busy || n == 0) ? null : _collect,
            icon: const Icon(Icons.check_circle),
            label: Text(_busy ? 'Ho raha hai...' : 'Jama karein'),
          ),
        ]),
      ),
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

/* ======================= Baaki fees (defaulters) ======================= */

class FeeDefaultersScreen extends StatefulWidget {
  const FeeDefaultersScreen({super.key});

  @override
  State<FeeDefaultersScreen> createState() => _FeeDefaultersScreenState();
}

class _FeeDefaultersScreenState extends State<FeeDefaultersScreen> {
  List<dynamic> _classes = [];
  int? _classId;
  String _q = '';
  int _version = 0;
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

  String _reminder(Map<String, dynamic> r, String school) {
    final father = asStr(r['father_name']);
    return 'Namaste ${father.isEmpty ? 'Abhibhavak' : father} ji,\n'
        '${asStr(r['name'])} (${asStr(r['class_name'])}) ki ${money(r['due_now'])} fees baaki hai: ${asStr(r['pending'])}.\n'
        'Kripya jaldi school office mein jama karein.\n— $school';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Baaki Fees')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Row(children: [
            Expanded(
              child: ClassDropdown(
                classes: _classes,
                value: _classId,
                allowAll: true,
                onChanged: (v) => setState(() => _classId = v),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _search,
                decoration: const InputDecoration(labelText: 'Khojein', prefixIcon: Icon(Icons.search)),
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 500), () {
                    if (mounted) setState(() => _q = v.trim());
                  });
                },
              ),
            ),
          ]),
        ),
        Expanded(
          child: ApiView(
            key: ValueKey('def-$_classId-$_q-$_version'),
            load: () => Api.get('fee_defaulters', {if (_classId != null) 'class_id': _classId, if (_q.isNotEmpty) 'q': _q}),
            builder: (context, data, reload) {
              final d = asMap(data);
              final rows = asList(d['rows']).map(asMap).toList();
              final school = asStr(d['school_name'], asStr(Api.school?['name']));
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  StatRow(children: [
                    StatTile(label: 'Students', value: '${asInt(d['count'])}', icon: Icons.groups, color: const Color(0xFFD97706)),
                    StatTile(label: 'Kul baaki (ab tak)', value: money(d['total_due']), icon: Icons.pending_actions, color: const Color(0xFFDC2626)),
                  ]),
                  const SizedBox(height: 12),
                  if (rows.isEmpty) const EmptyView(text: 'Koi baaki fees nahi hai. 🎉', icon: Icons.verified),
                  for (final r in rows)
                    AppCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(asStr(r['name']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                              Text('${asStr(r['class_name'])} • Roll ${asStr(r['roll_no'], '-')} • ${asStr(r['admission_no'])}',
                                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
                              if (asStr(r['father_name']).isNotEmpty || asStr(r['phone']).isNotEmpty)
                                Text([asStr(r['father_name']), asStr(r['phone'])].where((x) => x.isNotEmpty).join(' • '),
                                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
                            ]),
                          ),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Text(money(r['due_now']), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: statusColor('Absent'))),
                            if (asNum(r['total_due']) > asNum(r['due_now']))
                              Text('Session: ${money(r['total_due'])}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                          ]),
                        ]),
                        const SizedBox(height: 8),
                        Text(asStr(r['pending']), style: TextStyle(color: Colors.grey.shade800, fontSize: 12.5)),
                        const SizedBox(height: 8),
                        Row(children: [
                          FilledButton.tonalIcon(
                            onPressed: () async {
                              await go(context, FeeCollectScreen(initialStudentId: asInt(r['student_id'])));
                              if (mounted) setState(() => _version++);
                            },
                            icon: const Icon(Icons.payments, size: 18),
                            label: const Text('Fees lein'),
                          ),
                          const Spacer(),
                          if (asStr(r['phone']).isNotEmpty) ...[
                            IconButton(
                              tooltip: 'Call',
                              onPressed: () => callPhone(context, asStr(r['phone'])),
                              icon: const Icon(Icons.call, color: Color(0xFF2563EB)),
                            ),
                            IconButton(
                              tooltip: 'WhatsApp reminder',
                              onPressed: () => openWhatsApp(context, asStr(r['phone']), _reminder(r, school)),
                              icon: const Icon(Icons.chat, color: Color(0xFF16A34A)),
                            ),
                          ],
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
