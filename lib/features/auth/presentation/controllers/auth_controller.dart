import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/services/local_cache_service.dart';
import '../../../../core/services/session_manager.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/usecases/auth_use_cases.dart';

enum AuthStatus { initializing, unauthenticated, authenticated }

/// Presentation state for the whole session lifecycle.
class AuthController extends ChangeNotifier {
  AuthController({
    required AuthUseCases useCases,
    required SessionManager sessionManager,
    required SocketService socketService,
    required LocalCacheService cacheService,
  })  : _useCases = useCases,
        _sessionManager = sessionManager,
        _socketService = socketService,
        _cacheService = cacheService {
    _sessionManager.addListener(_handleSessionChanged);
  }

  final AuthUseCases _useCases;
  final SessionManager _sessionManager;
  final SocketService _socketService;
  final LocalCacheService _cacheService;

  AuthStatus _status = AuthStatus.initializing;
  bool _busy = false;
  String? _errorMessage;
  bool _started = false;

  AuthStatus get status => _status;
  bool get busy => _busy;
  bool get isAuthenticated => _status == AuthStatus.authenticated;
  String? get errorMessage => _errorMessage;
  AuthUser? get user => _sessionManager.user;

  /// Restores the persisted session and connects real-time channels.
  Future<void> initialize() async {
    if (_started) return;
    _started = true;
    _status = AuthStatus.initializing;
    notifyListeners();

    final session = await _useCases.restoreSession();
    if (session != null) {
      _activate(session);
      _status = AuthStatus.authenticated;
    } else {
      _status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<bool> login({required String email, required String password}) {
    return _run(() => _useCases.loginWithPassword(
          email: email,
          password: password,
        ));
  }

  Future<bool> register({
    required String email,
    required String password,
    String? name,
    String? phone,
  }) {
    return _run(() => _useCases.register(
          email: email,
          password: password,
          name: name,
          phone: phone,
        ));
  }

  Future<bool> requestLoginCode({required String phone}) async {
    if (_busy) return false;
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _useCases.requestLoginCode(phone: phone);
      return true;
    } catch (error) {
      _errorMessage = _messageOf(error);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> verifyLoginCode({
    required String phone,
    required String code,
    String? name,
  }) {
    return _run(() => _useCases.verifyLoginCode(
          phone: phone,
          code: code,
          name: name,
        ));
  }

  Future<void> logout() async {
    if (_busy) return;
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _useCases.logout();
    } finally {
      _deactivate();
      _status = AuthStatus.unauthenticated;
      _busy = false;
      notifyListeners();
    }
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> _run(Future<AuthSession> Function() action) async {
    if (_busy) return false;
    _busy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final session = await action();
      _activate(session);
      _status = AuthStatus.authenticated;
      return true;
    } catch (error) {
      _errorMessage = _messageOf(error);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  void _activate(AuthSession session) {
    _cacheService.setScope(
      userId: session.user.id,
      tenantId: session.user.tenantId,
    );
    _socketService.connect(token: session.tokens.accessToken);
  }

  void _deactivate() {
    _socketService.disconnect();
    _cacheService.clearScope();
  }

  void _handleSessionChanged() {
    // The auth interceptor clears SessionManager when refresh fails.
    if (!_sessionManager.isAuthenticated &&
        _status == AuthStatus.authenticated) {
      _deactivate();
      _status = AuthStatus.unauthenticated;
      notifyListeners();
    }
  }

  String _messageOf(Object error) {
    if (error is AppException) return error.message;
    return 'Something went wrong. Please try again.';
  }

  @override
  void dispose() {
    _sessionManager.removeListener(_handleSessionChanged);
    super.dispose();
  }
}
