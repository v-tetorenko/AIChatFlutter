import 'package:flutter/material.dart';

import '../services/database_service.dart';
import 'chat_screen.dart';

/// Экран повторного входа: предлагает ввести PIN или сбросить ключ.
class PinEntryScreen extends StatefulWidget {
  const PinEntryScreen({super.key});

  @override
  State<PinEntryScreen> createState() => _PinEntryScreenState();
}

class _PinEntryScreenState extends State<PinEntryScreen> {
  final _pinController = TextEditingController();
  String? _error;
  bool _isLoading = false;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _onSubmitPin() async {
    final pin = _pinController.text.trim();
    if (pin.isEmpty) {
      setState(() => _error = 'Введите PIN');
      return;
    }

    final auth = await DatabaseService().getAuth();
    if (auth == null) {
      // Данные авторизации исчезли — возвращаемся к вводу ключа
      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/');
      }
      return;
    }

    final storedPin = auth['pin'] as String? ?? '';
    if (pin == storedPin) {
      if (mounted) {
        Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const ChatScreen()));
      }
    } else {
      setState(() => _error = 'Неверный PIN. Попробуйте ещё раз.');
    }
  }

  Future<void> _onResetKey() async {
    setState(() => _isLoading = true);
    await DatabaseService().clearAuth();
    if (mounted) {
      // Возвращаемся в корневой маршрут — гейт покажет экран ввода ключа
      Navigator.of(context).pushReplacementNamed('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Вход в приложение')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Введите PIN-код',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _pinController,
              decoration: const InputDecoration(
                labelText: 'PIN (4 цифры)',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 4,
              autofocus: true,
              onSubmitted: (_) => _onSubmitPin(),
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Container(
                padding: const EdgeInsets.all(12),
                color: Colors.red.withOpacity(0.1),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isLoading ? null : _onSubmitPin,
              child: const Text('Войти'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _isLoading ? null : _onResetKey,
              child: const Text('Сбросить ключ'),
            ),
          ],
        ),
      ),
    );
  }
}
