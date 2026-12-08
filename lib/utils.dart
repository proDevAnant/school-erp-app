import 'package:flutter/material.dart';

import 'api.dart';

/* ---------- JSON se safe values ---------- */
String asStr(dynamic v, [String d = '']) => v == null ? d : v.toString();
num asNum(dynamic v) => v is num ? v : (num.tryParse(asStr(v)) ?? 0);
int asInt(dynamic v) => asNum(v).toInt();
bool asBool(dynamic v) => v == true || v == 1 || v == '1' || v == 'true';
List<dynamic> asList(dynamic v) => v is List ? v : const [];
Map<String, dynamic> asMap(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

/* ---------- Date ---------- */
const monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const fullMonthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];
const weekDays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
const weekDaysHindi = {
  'Monday': 'Somvar',
  'Tuesday': 'Mangalvar',
  'Wednesday': 'Budhvar',
  'Thursday': 'Guruvar',
  'Friday': 'Shukravar',
  'Saturday': 'Shanivar',
};

String two(int x) => x.toString().padLeft(2, '0');
String ymd(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

DateTime? parseDate(dynamic v) {
  final t = asStr(v);
  if (t.length < 10) return null;
  return DateTime.tryParse(t.substring(0, 10));
}

String fmtDate(dynamic v) {
  final d = parseDate(v);
  if (d == null) return asStr(v, '—').isEmpty ? '—' : asStr(v, '—');
  return '${two(d.day)} ${monthNames[d.month - 1]} ${d.year}';
}

String fmtTime(dynamic v) {
  final t = asStr(v);
  if (t.length < 5) return t;
  final h = int.tryParse(t.substring(0, 2)) ?? 0;
  final m = t.substring(3, 5);
  final h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
  return '$h12:$m ${h < 12 ? 'AM' : 'PM'}';
}

/* ---------- Paisa (Indian format: 1,25,000) ---------- */
String inr(num v) {
  final neg = v < 0;
  final cents = (v.abs() * 100).round();
  final whole = cents ~/ 100;
  final frac = cents % 100;
  var w = whole.toString();
  if (w.length > 3) {
    final last3 = w.substring(w.length - 3);
    var rest = w.substring(0, w.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    w = '${parts.join(',')},$last3';
  }
  return '${neg ? '-' : ''}$w${frac > 0 ? '.${two(frac)}' : ''}';
}

String money(dynamic v) {
  final cur = asStr(Api.school?['currency'], '₹');
  return '$cur ${inr(asNum(v))}';
}

/* ---------- Colors ---------- */
Color hexColor(String? h, Color fallback) {
  if (h == null) return fallback;
  final x = h.replaceAll('#', '');
  if (x.length != 6) return fallback;
  final v = int.tryParse(x, radix: 16);
  return v == null ? fallback : Color(0xFF000000 | v);
}

Color statusColor(String status) {
  switch (status) {
    case 'Present':
    case 'Paid':
    case 'Pass':
    case 'Submitted':
    case 'Graded':
    case 'Published':
    case 'A+':
    case 'A':
      return const Color(0xFF16A34A);
    case 'Absent':
    case 'Fail':
    case 'Overdue':
    case 'F':
      return const Color(0xFFDC2626);
    case 'Late':
    case 'Half-Day':
    case 'Partial':
    case 'Pending':
    case 'Draft':
    case 'C':
    case 'D':
      return const Color(0xFFD97706);
    case 'B+':
    case 'B':
      return const Color(0xFF2563EB);
    default:
      return const Color(0xFF64748B);
  }
}

/* ---------- Chhote helpers ---------- */
String errText(Object e) => e is ApiException ? e.message : 'Kuch galat ho gaya. Dobara koshish karein.';

void toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : null,
      behavior: SnackBarBehavior.floating,
    ));
}

Future<bool> confirmDialog(BuildContext context, String title, String message, {String okText = 'Haan'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Nahi')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(okText)),
      ],
    ),
  );
  return r ?? false;
}

Future<T?> go<T>(BuildContext context, Widget page) {
  return Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));
}

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  final f = parts.first.substring(0, 1);
  final l = parts.length > 1 ? parts.last.substring(0, 1) : '';
  return (f + l).toUpperCase();
}

String className(Map<String, dynamic> m) => '${asStr(m['class_name'])} ${asStr(m['section'])}'.trim();
