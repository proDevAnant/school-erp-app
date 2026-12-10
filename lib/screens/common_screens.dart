import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../utils.dart';
import '../widgets.dart';
import 'login_screen.dart';

/* ======================= Logout ======================= */

Future<void> logoutFlow(BuildContext context) async {
  final ok = await confirmDialog(context, 'Logout', 'Kya aap app se logout karna chahte hain?', okText: 'Logout');
  if (!ok) return;
  await Api.logout();
  if (!context.mounted) return;
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginScreen()),
    (route) => false,
  );
}

/* ======================= Profile ======================= */

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final u = Api.user ?? {};
    final p = Api.profile ?? {};
    final rows = <List<String>>[
      ['Naam', asStr(u['name'])],
      ['Email', asStr(u['email'])],
      ['Mobile', asStr(u['phone'])],
    ];
    if (Api.role == 'student') {
      rows.addAll([
        ['Class', asStr(p['class_name'])],
        ['Roll No', asStr(p['roll_no'])],
        ['Admission No', asStr(p['admission_no'])],
        ['Janm tithi', fmtDate(p['dob'])],
        ['Gender', asStr(p['gender'])],
        ['Blood group', asStr(p['blood_group'])],
        ['Pita ka naam', asStr(p['father_name'])],
        ['Mata ka naam', asStr(p['mother_name'])],
        ['Pata', asStr(p['address'])],
      ]);
    } else if (Api.role == 'teacher') {
      rows.addAll([
        ['Employee ID', asStr(p['employee_id'])],
        ['Pad', asStr(p['designation'])],
        ['Vibhag', asStr(p['department'])],
        ['Yogyata', asStr(p['qualification'])],
        ['Joining', fmtDate(p['join_date'])],
      ]);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Meri Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          HeroCard(name: asStr(u['name']), photo: asStr(u['photo']), lines: [asStr(u['email'])]),
          const SizedBox(height: 14),
          AppCard(child: Column(children: [for (final r in rows) KeyValue(r[0], r[1])])),
          const SizedBox(height: 8),
          AppCard(
            onTap: () => showDialog(context: context, builder: (_) => const _ChangePasswordDialog()),
            child: const Row(children: [
              Icon(Icons.password_rounded),
              SizedBox(width: 12),
              Expanded(child: Text('Password badlein', style: TextStyle(fontWeight: FontWeight.w700))),
              Icon(Icons.chevron_right),
            ]),
          ),
          AppCard(
            onTap: () => logoutFlow(context),
            child: const Row(children: [
              Icon(Icons.logout, color: Colors.red),
              SizedBox(width: 12),
              Expanded(child: Text('Logout', style: TextStyle(fontWeight: FontWeight.w700, color: Colors.red))),
            ]),
          ),
          const SizedBox(height: 10),
          Text(
            '${asStr(Api.school?['name'])}\n${asStr(Api.school?['phone'])}',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  String? _err;

  Future<void> _save() async {
    if (_new.text.length < 6) {
      setState(() => _err = 'Naya password kam se kam 6 akshar ka ho.');
      return;
    }
    if (_new.text != _again.text) {
      setState(() => _err = 'Dono naye password ek jaise nahi hain.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await Api.post('change_password', {'old_password': _old.text, 'new_password': _new.text});
      if (!mounted) return;
      Navigator.pop(context);
      toast(context, 'Password badal gaya.');
    } catch (e) {
      if (mounted) setState(() => _err = errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Password badlein'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _old, obscureText: true, decoration: const InputDecoration(labelText: 'Purana password')),
          const SizedBox(height: 10),
          TextField(controller: _new, obscureText: true, decoration: const InputDecoration(labelText: 'Naya password')),
          const SizedBox(height: 10),
          TextField(controller: _again, obscureText: true, decoration: const InputDecoration(labelText: 'Naya password dobara')),
          if (_err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_err!, style: const TextStyle(color: Colors.red))),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _busy ? null : _save, child: const Text('Save')),
      ],
    );
  }
}

/* ======================= Notices ======================= */

class NoticesScreen extends StatefulWidget {
  const NoticesScreen({super.key});

  @override
  State<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends State<NoticesScreen> {
  final _key = GlobalKey<ApiViewState>();

  bool get _canPost => Api.role == 'teacher' || Api.isAdmin;

  Future<void> _delete(Map<String, dynamic> n) async {
    final ok = await confirmDialog(context, 'Notice hatayein?', asStr(n['title']), okText: 'Hatayein');
    if (!ok) return;
    try {
      await Api.post('notice_delete', {'id': n['id']});
      if (!mounted) return;
      toast(context, 'Notice hata diya.');
      _key.currentState?.reload();
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notice Board')),
      floatingActionButton: _canPost
          ? FloatingActionButton.extended(
              onPressed: () async {
                final added = await go<bool>(context, const AddNoticeScreen());
                if (added == true) _key.currentState?.reload();
              },
              icon: const Icon(Icons.add),
              label: const Text('Naya notice'),
            )
          : null,
      body: ApiView(
        key: _key,
        load: () => Api.get('notices'),
        builder: (context, data, reload) {
          final list = asList(data);
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            children: [
              if (list.isEmpty) const EmptyView(text: 'Abhi koi notice nahi hai.', icon: Icons.campaign_outlined),
              for (final x in list) _noticeCard(asMap(x)),
            ],
          );
        },
      ),
    );
  }

  Widget _noticeCard(Map<String, dynamic> n) {
    final canDelete = Api.isAdmin || (Api.role == 'teacher' && asInt(n['posted_by']) == Api.userId);
    final target = asStr(n['target_role'], 'all');
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (asBool(n['is_pinned'])) const Padding(padding: EdgeInsets.only(right: 6, top: 2), child: Icon(Icons.push_pin, size: 18, color: Colors.orange)),
          Expanded(child: Text(asStr(n['title']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
          if (canDelete)
            InkWell(
              onTap: () => _delete(n),
              child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.delete_outline, color: Colors.red, size: 20)),
            ),
        ]),
        const SizedBox(height: 8),
        SelectableText(asStr(n['content']), style: const TextStyle(height: 1.45)),
        const SizedBox(height: 10),
        Row(children: [
          Icon(Icons.access_time, size: 14, color: Colors.grey.shade600),
          const SizedBox(width: 4),
          Text(fmtDate(n['created_at']), style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
          if (asStr(n['posted_by_name']).isNotEmpty)
            Expanded(
              child: Text('  •  ${asStr(n['posted_by_name'])}',
                  overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
            )
          else
            const Spacer(),
          if (Api.role != 'student' && target != 'all') StatusChip(targetLabel(target), color: Colors.blueGrey),
        ]),
      ]),
    );
  }
}

String targetLabel(String t) {
  const m = {
    'all': 'Sabke liye',
    'student': 'Students',
    'parent': 'Parents',
    'teacher': 'Teachers',
    'staff': 'Staff',
    'accountant': 'Accountant',
  };
  return m[t] ?? t;
}

class AddNoticeScreen extends StatefulWidget {
  const AddNoticeScreen({super.key});

  @override
  State<AddNoticeScreen> createState() => _AddNoticeScreenState();
}

class _AddNoticeScreenState extends State<AddNoticeScreen> {
  final _title = TextEditingController();
  final _content = TextEditingController();
  String _target = 'all';
  bool _pinned = false;
  bool _busy = false;

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _content.text.trim().isEmpty) {
      toast(context, 'Title aur notice likhein.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await Api.post('notice_add', {
        'title': _title.text.trim(),
        'content': _content.text.trim(),
        'target_role': _target,
        'is_pinned': _pinned ? '1' : '0',
      });
      if (!mounted) return;
      toast(context, 'Notice post ho gaya.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) toast(context, errText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final targets = ['all', 'student', 'parent', 'teacher', 'staff', 'accountant'];
    return Scaffold(
      appBar: AppBar(title: const Text('Naya Notice')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _title, decoration: const InputDecoration(labelText: 'Title')),
          const SizedBox(height: 14),
          TextField(controller: _content, minLines: 5, maxLines: 12, decoration: const InputDecoration(labelText: 'Notice', alignLabelWithHint: true)),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: _target,
            decoration: const InputDecoration(labelText: 'Kisko dikhe'),
            items: [for (final t in targets) DropdownMenuItem(value: t, child: Text(targetLabel(t)))],
            onChanged: (v) => setState(() => _target = v ?? 'all'),
          ),
          if (Api.isAdmin)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Upar pin karein'),
              value: _pinned,
              onChanged: (v) => setState(() => _pinned = v),
            ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _busy ? null : _save,
            icon: const Icon(Icons.send),
            label: Text(_busy ? 'Post ho raha hai...' : 'Post karein'),
          ),
        ],
      ),
    );
  }
}

/* ======================= Timetable (student / teacher) ======================= */

class TimetableScreen extends StatelessWidget {
  const TimetableScreen({super.key, required this.action});
  final String action; // student_timetable | teacher_timetable

  @override
  Widget build(BuildContext context) {
    final wd = DateTime.now().weekday;
    final initial = wd > 6 ? 0 : wd - 1;
    return DefaultTabController(
      length: weekDays.length,
      initialIndex: initial,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Timetable'),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [for (final d in weekDays) Tab(text: weekDaysHindi[d] ?? d)],
          ),
        ),
        body: ApiView(
          load: () => Api.get(action),
          builder: (context, data, reload) {
            final all = asList(data).map(asMap).toList();
            return TabBarView(
              children: [
                for (final day in weekDays)
                  ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (all.where((t) => t['day_of_week'] == day).isEmpty)
                        const EmptyView(text: 'Is din koi period nahi hai.', icon: Icons.free_breakfast_outlined),
                      for (final t in all.where((t) => t['day_of_week'] == day)) _ttCard(t),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _ttCard(Map<String, dynamic> t) {
    final sub = action == 'teacher_timetable' ? className(t) : asStr(t['teacher_name']);
    return AppCard(
      child: Row(children: [
        Container(
          width: 80,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(10)),
          child: Column(children: [
            Text(fmtTime(t['start_time']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            Text(fmtTime(t['end_time']), style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(asStr(t['subject_name'], 'Period'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            if (sub.isNotEmpty) Text(sub, style: TextStyle(color: Colors.grey.shade700)),
            if (asStr(t['room_no']).isNotEmpty) Text('Room: ${asStr(t['room_no'])}', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
          ]),
        ),
      ]),
    );
  }
}

/* ======================= Fee receipt ======================= */

class ReceiptScreen extends StatelessWidget {
  const ReceiptScreen({super.key, required this.receiptNo, this.admin = false, this.data});
  final String receiptNo;
  final bool admin;
  final Map<String, dynamic>? data;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fee Receipt')),
      body: data != null
          ? ListView(padding: const EdgeInsets.all(16), children: [ReceiptCard(r: data!)])
          : ApiView(
              load: () => Api.get(admin ? 'receipt' : 'student_receipt', {'receipt_no': receiptNo}),
              builder: (context, d, reload) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [ReceiptCard(r: asMap(d))],
              ),
            ),
    );
  }
}

class ReceiptCard extends StatelessWidget {
  const ReceiptCard({super.key, required this.r});
  final Map<String, dynamic> r;

  List<Map<String, dynamic>> _items() {
    final list = asList(r['items']).map(asMap).toList();
    if (list.isNotEmpty) return list;
    return [
      {'name': asStr(r['fee_name'], 'Fee'), 'period': '', 'amount': r['amount']}
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = asMap(r['school']);
    final c = Theme.of(context).colorScheme.primary;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E9F2)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: c, borderRadius: const BorderRadius.vertical(top: Radius.circular(16))),
            child: Column(children: [
              Text(asStr(s['name']), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
              if (asStr(s['address']).isNotEmpty)
                Text(asStr(s['address']), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 8),
              const Text('FEE RECEIPT', style: TextStyle(color: Colors.white, letterSpacing: 2, fontWeight: FontWeight.w700)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              KeyValue('Receipt No', asStr(r['receipt_no'])),
              KeyValue('Date', fmtDate(r['date'])),
              const Divider(),
              KeyValue('Student', asStr(r['student_name'])),
              KeyValue('Class', asStr(r['class_name'])),
              KeyValue('Admission No', asStr(r['admission_no'])),
              if (asStr(r['roll_no']).isNotEmpty) KeyValue('Roll No', asStr(r['roll_no'])),
              const Divider(),
              for (final it in _items())
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(asStr(it['name']), style: const TextStyle(fontWeight: FontWeight.w600)),
                        if (asStr(it['period']).isNotEmpty)
                          Text(asStr(it['period']), style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                      ]),
                    ),
                    Text(money(it['amount']), style: const TextStyle(fontWeight: FontWeight.w600)),
                  ]),
                ),
              if (_items().length > 1) KeyValue('Total', money(r['amount'])),
              if (asNum(r['discount']) > 0) KeyValue('Discount', '- ${money(r['discount'])}'),
              if (asNum(r['fine']) > 0) KeyValue('Fine', '+ ${money(r['fine'])}'),
              KeyValue('Payment mode', asStr(r['txn_ref']).isEmpty ? asStr(r['mode']) : '${asStr(r['mode'])} • ${asStr(r['txn_ref'])}'),
              if (asStr(r['remarks']).isNotEmpty) KeyValue('Remark', asStr(r['remarks'])),
              if (asStr(r['collected_by']).isNotEmpty) KeyValue('Jama kiya', asStr(r['collected_by'])),
              const Divider(),
              Row(children: [
                const Expanded(child: Text('Kul jama', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                Text(money(r['paid_amount']), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF16A34A))),
              ]),
              if (asStr(r['in_words']).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(asStr(r['in_words']), style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey.shade700, fontSize: 12.5)),
                ),
              if (asNum(r['balance_due']) > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: KeyValue('Abhi tak baaki', money(r['balance_due']), bold: true),
                ),
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerRight, child: StatusChip(asStr(r['status'], 'Paid'))),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      if (Api.role != 'student')
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
            onPressed: () => openWhatsApp(context, asStr(r['phone']), receiptText(r)),
            icon: const Icon(Icons.chat),
            label: const Text('WhatsApp par bhejein'),
          ),
        ),
      OutlinedButton.icon(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: receiptText(r)));
          if (context.mounted) toast(context, 'Receipt copy ho gayi. WhatsApp par paste kar sakte hain.');
        },
        icon: const Icon(Icons.copy),
        label: const Text('Receipt copy karein'),
      ),
    ]);
  }
}
