import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';

class ApiException implements Exception {
  ApiException(this.message, [this.code = 0]);
  final String message;
  final int code;
  @override
  String toString() => message;
}

/// PHP backend se baat karne wala class. Login token phone mein save rehta hai.
class Api {
  static String? token;
  static Map<String, dynamic>? user;
  static Map<String, dynamic>? profile;
  static Map<String, dynamic>? school;
  static VoidCallback? onSessionExpired;

  static const _timeout = Duration(seconds: 30);

  static bool get isLoggedIn => token != null && user != null;
  static String get role => (user?['role'] ?? '').toString();
  static int get userId => int.tryParse('${user?['id']}') ?? 0;
  static bool get isAdmin => role == 'admin' || role == 'superadmin';

  static Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    token = p.getString('token');
    user = _decode(p.getString('user'));
    profile = _decode(p.getString('profile'));
    school = _decode(p.getString('school'));
  }

  static Map<String, dynamic>? _decode(String? s) {
    if (s == null || s.isEmpty) return null;
    try {
      final v = jsonDecode(s);
      return v is Map ? Map<String, dynamic>.from(v) : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    if (token == null) {
      await p.remove('token');
      await p.remove('user');
      await p.remove('profile');
    } else {
      await p.setString('token', token!);
      await p.setString('user', jsonEncode(user));
      await p.setString('profile', jsonEncode(profile));
    }
    if (school != null) await p.setString('school', jsonEncode(school));
  }

  static Future<void> saveSchool(Map<String, dynamic> s) async {
    school = s;
    await _save();
  }

  static Uri _uri(String action, [Map<String, dynamic>? query]) {
    final q = <String, String>{'action': action};
    query?.forEach((k, v) {
      if (v != null) q[k] = v.toString();
    });
    return Uri.parse(AppConfig.apiBase).replace(queryParameters: q);
  }

  static Map<String, String> get _headers => {
        'Accept': 'application/json',
        'Content-Type': 'application/json; charset=utf-8',
        if (token != null) 'Authorization': 'Bearer $token',
        if (token != null) 'X-Auth-Token': token!,
      };

  static Future<dynamic> get(String action, [Map<String, dynamic>? query]) {
    return _send(action, () => http.get(_uri(action, query), headers: _headers));
  }

  static Future<dynamic> post(String action, [Map<String, dynamic>? body]) {
    return _send(action, () => http.post(_uri(action), headers: _headers, body: jsonEncode(body ?? {})));
  }

  static Future<dynamic> _send(String action, Future<http.Response> Function() call) async {
    http.Response res;
    try {
      res = await call().timeout(_timeout);
    } on SocketException {
      throw ApiException('Internet connection nahi hai. Check karke dobara koshish karein.');
    } on TimeoutException {
      throw ApiException('Server jawab nahi de raha. Thodi der baad koshish karein.');
    } on HandshakeException {
      throw ApiException('Website ka SSL (https) sahi nahi hai.');
    } on http.ClientException {
      throw ApiException('Server se connection nahi ho paya. Internet check karein.');
    }

    dynamic body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw ApiException('Server se sahi jawab nahi mila (code ${res.statusCode}). API link check karein.', res.statusCode);
    }
    if (body is! Map) throw ApiException('Server ka jawab samajh nahi aaya.', res.statusCode);

    if (body['ok'] == true) return body['data'];

    final msg = (body['error'] ?? 'Kuch galat ho gaya.').toString();
    if (res.statusCode == 401 && action != 'login' && token != null) {
      await clearSession();
      onSessionExpired?.call();
    }
    throw ApiException(msg, res.statusCode);
  }

  static Future<void> login(String email, String password, String role) async {
    final data = await post('login', {
      'email': email,
      'password': password,
      'role': role,
      'device': 'Android app',
    });
    final d = Map<String, dynamic>.from(data as Map);
    token = d['token'].toString();
    user = Map<String, dynamic>.from(d['user'] as Map);
    profile = d['profile'] is Map ? Map<String, dynamic>.from(d['profile'] as Map) : null;
    if (d['school'] is Map) school = Map<String, dynamic>.from(d['school'] as Map);
    await _save();
  }

  /// App khulne par user/school ki taaza jaankari
  static Future<void> refreshMe() async {
    final data = await get('me');
    final d = Map<String, dynamic>.from(data as Map);
    user = Map<String, dynamic>.from(d['user'] as Map);
    profile = d['profile'] is Map ? Map<String, dynamic>.from(d['profile'] as Map) : null;
    if (d['school'] is Map) school = Map<String, dynamic>.from(d['school'] as Map);
    await _save();
  }

  static Future<void> logout() async {
    try {
      await post('logout');
    } catch (_) {}
    await clearSession();
  }

  static Future<void> clearSession() async {
    token = null;
    user = null;
    profile = null;
    await _save();
  }
}
