import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// إعدادات مشروع Firebase (مفتاح الويب ليس سرياً، والحماية بقواعد قاعدة البيانات)
const apiKey = 'AIzaSyB9RmBD6im8gvW-MB5UsDuSaBDtNtgF8WI';
const dbUrl =
    'https://khairat-2a330-default-rtdb.europe-west1.firebasedatabase.app';
const employeeEmail = 'khairat.emp@example.com';

const _lists = ['engineers', 'workers', 'admins', 'notes', 'farms'];
const _timeout = Duration(seconds: 20);

typedef Item = Map<String, String>;

class AppError implements Exception {
  const AppError(this.message, {this.expired = false, this.denied = false});
  final String message;
  final bool expired;
  final bool denied;
}

String errorText(Object e) =>
    e is AppError ? e.message : 'لا يوجد اتصال بالإنترنت';

final store = Store();

/// البيانات في الذاكرة فقط: التطبيق يعمل بالإنترنت ولا يحفظ نسخة على الجهاز.
class Store extends ChangeNotifier {
  Map<String, List<Item>> data = {};
  bool isAdmin = false;
  String? offline; // رسالة الخطأ عند تعذر الاتصال

  String? _token;
  String? _refresh;
  DateTime _expires = DateTime(0);
  int _generation = 0;

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<bool> restore() async {
    _refresh = (await _prefs).getString('refresh');
    return _refresh != null;
  }

  Map<String, dynamic> _auth(http.Response res) {
    final body = jsonDecode(utf8.decode(res.bodyBytes));
    if (res.statusCode == 200) return body as Map<String, dynamic>;
    final code = '${body['error']?['message']}';
    if (code.startsWith('TOO_MANY')) {
      throw const AppError('محاولات كثيرة، انتظر قليلاً ثم أعد المحاولة');
    }
    if (code.contains('CREDENTIALS') ||
        code.contains('PASSWORD') ||
        code.contains('EMAIL')) {
      throw const AppError('البريد أو كلمة المرور غير صحيحة');
    }
    if (code.contains('TOKEN') || code.startsWith('USER_')) {
      throw const AppError('انتهت الجلسة، سجّل الدخول من جديد', expired: true);
    }
    throw AppError('تعذر تسجيل الدخول: $code');
  }

  Future<http.Response> _identity(String action, Map<String, dynamic> body) =>
      http
          .post(
              Uri.parse('https://identitytoolkit.googleapis.com/v1/'
                  'accounts:$action?key=$apiKey'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(body))
          .timeout(_timeout);

  Future<void> _keep(String token, String refresh, String seconds) async {
    _token = token;
    _refresh = refresh;
    _expires = DateTime.now()
        .add(Duration(seconds: (int.tryParse(seconds) ?? 3600) - 60));
    await (await _prefs).setString('refresh', refresh);
  }

  Future<void> login(String email, String password) async {
    final json = _auth(await _identity('signInWithPassword', {
      'email': email,
      'password': password,
      'returnSecureToken': true,
    }));
    await _keep(json['idToken'], json['refreshToken'], json['expiresIn']);
  }

  Future<void> resetPassword(String email) async {
    _auth(await _identity(
        'sendOobCode', {'requestType': 'PASSWORD_RESET', 'email': email}));
  }

  Future<void> logout() async {
    _generation++;
    _token = null;
    _refresh = null;
    data = {};
    isAdmin = false;
    offline = null;
    await (await _prefs).remove('refresh');
    notifyListeners();
  }

  Future<String> _validToken() async {
    if (_token != null && DateTime.now().isBefore(_expires)) return _token!;
    final json = _auth(await http.post(
        Uri.parse('https://securetoken.googleapis.com/v1/token?key=$apiKey'),
        body: {
          'grant_type': 'refresh_token',
          'refresh_token': _refresh ?? '',
        }).timeout(_timeout));
    await _keep(json['id_token'], json['refresh_token'], json['expires_in']);
    return _token!;
  }

  Future<dynamic> _db(String method, String path, [Object? body]) async {
    final token = await _validToken();
    final request =
        http.Request(method, Uri.parse('$dbUrl/$path.json?auth=$token'));
    if (body != null) request.body = jsonEncode(body);
    final res = await http.Response.fromStream(
            await request.send().timeout(_timeout))
        .timeout(_timeout);
    if (res.statusCode == 401 || res.statusCode == 403) {
      throw const AppError('لا توجد صلاحية (تأكد من نشر قواعد قاعدة البيانات)',
          denied: true);
    }
    if (res.statusCode != 200) {
      throw AppError('خطأ من الخادم (${res.statusCode})');
    }
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  Item _item(String id, Object? raw) => {
        if (raw is Map)
          for (final e in raw.entries) '${e.key}': '${e.value}',
        'id': id,
      };

  /// يجلب البيانات. نجاح قراءة الرواتب يعني أن الحساب حساب المسؤول.
  Future<void> load() async {
    final generation = ++_generation;
    final raw = await _db('GET', 'data') as Map? ?? {};
    Map? salaries;
    var admin = true;
    try {
      salaries = await _db('GET', 'salaries') as Map?;
    } on AppError catch (e) {
      if (!e.denied) rethrow;
      admin = false;
    }
    if (generation != _generation) return;

    final next = <String, List<Item>>{};
    for (final key in _lists) {
      final map = raw[key] as Map? ?? {};
      final ids = map.keys.map((k) => '$k').toList()..sort();
      next[key] = [for (final id in ids) _item(id, map[id])];
    }
    // 13 مزرعة ثابتة تُدمج معها التعديلات المحفوظة
    final saved = raw['farms'] as Map? ?? {};
    next['farms'] = [
      for (var i = 1; i <= 13; i++)
        {
          'name': 'مزرعة $i',
          ..._item('f${'$i'.padLeft(2, '0')}',
              saved['f${'$i'.padLeft(2, '0')}']),
        },
    ];
    for (final worker in next['workers']!) {
      final salary = salaries?[worker['id']];
      if (salary != null) worker['salary'] = '$salary';
    }
    data = next;
    isAdmin = admin;
    offline = null;
    notifyListeners();
  }

  /// تحديث دوري: يظهر شاشة "لا يوجد اتصال" عند الفشل.
  Future<void> refresh() async {
    try {
      await load();
    } catch (e) {
      if (e is AppError && e.expired) rethrow;
      if (_refresh == null) return; // سُجّل الخروج أثناء التحديث
      offline = errorText(e);
      notifyListeners();
    }
  }

  String _newId() =>
      '${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(100000)}';

  /// يكتب عدة مسارات دفعة واحدة ثم يعيد التحميل.
  Future<void> _write(Map<String, Object?> changes) async {
    await _db('PATCH', '', changes);
    await refresh();
  }

  Future<void> put(String list, String? id, Item values) {
    final key = id ?? _newId();
    final clean = {...values}
      ..remove('id')
      ..remove('salary');
    return _write({
      'data/$list/$key': clean,
      // الرواتب في مسار منفصل لا يقرؤه الموظفون
      if (list == 'workers') 'salaries/$key': values['salary'],
    });
  }

  Future<void> remove(String list, String id) => _write({
        'data/$list/$id': null,
        if (list == 'workers') 'salaries/$id': null,
      });

  Future<void> saveFarm(Item old, Item values) => _write({
        'data/farms/${old['id']}': {...values}..remove('id'),
        // إبقاء العمال مرتبطين بالمزرعة بعد تغيير اسمها
        if (old['name'] != values['name'])
          for (final w in data['workers'] ?? <Item>[])
            if (w['site'] == old['name'])
              'data/workers/${w['id']}/site': values['name'],
      });
}
