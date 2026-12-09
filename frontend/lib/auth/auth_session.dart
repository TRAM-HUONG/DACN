import 'package:flutter/foundation.dart';

class AuthSession extends ChangeNotifier {
  static final AuthSession instance = AuthSession._internal();
  AuthSession._internal();

  String? _token;
  String? _role;
  String? _fullName;
  String? _userCode;
  String? _classCode;

  bool get isLoggedIn => _token != null && _token!.isNotEmpty;

  bool get isStudent =>
      isLoggedIn &&
      (_role?.toLowerCase() == 'sinhvien' || _role?.toLowerCase() == 'student');

  bool get isParent =>
      isLoggedIn &&
      (_role?.toLowerCase() == 'phuhuynh' || _role?.toLowerCase() == 'parent');

  bool get isAcademicOffice =>
      isLoggedIn &&
      (_role?.toLowerCase() == 'phongdaotao' || _role?.toLowerCase() == 'pdt');

  bool get isAdvisor =>
      isLoggedIn &&
      (_role?.toLowerCase() == 'covanhoctap' ||
          _role?.toLowerCase() == 'advisor' ||
          _role?.toLowerCase() == 'cvht');

  bool get isLecturer =>
      isLoggedIn &&
      (_role?.toLowerCase() == 'giangvien' ||
          _role?.toLowerCase() == 'lecturer');

  String? get token => _token;
  String? get role => _role;
  String? get fullName => _fullName;
  String? get userCode => _userCode;
  String? get classCode => _classCode;

  void login({
    required String token,
    required String role,
    String? fullName,
    String? userCode,
    String? classCode,
  }) {
    _token = token;
    _role = role;
    _fullName = fullName;
    _userCode = userCode;
    _classCode = classCode;
    notifyListeners();
  }

  void logout() {
    _token = null;
    _role = null;
    _fullName = null;
    _userCode = null;
    _classCode = null;
    notifyListeners();
  }
}
