import 'package:flutter/material.dart';

import '../services/database_service.dart';
import 'auth_first_screen.dart';
import 'pin_entry_screen.dart';

/// Гейт авторизации: решает, какой экран показать при запуске.
/// Если в БД есть сохранённый ключ и PIN — показываем экран ввода PIN,
/// иначе — экран первого входа (ввод API-ключа).
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _loading = true;
  bool _hasAuth = false;

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    final auth = await DatabaseService().getAuth();
    if (!mounted) return;
    setState(() {
      _hasAuth = auth != null;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return _hasAuth ? const PinEntryScreen() : const AuthFirstScreen();
  }
}
