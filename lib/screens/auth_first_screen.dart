import 'package:flutter/material.dart';

import '../api/openrouter_client.dart';
import '../api/auth_utils.dart';
import '../services/database_service.dart';
import 'chat_screen.dart';

/// Экран первого входа: ввод API-ключа, его проверка и генерация PIN.
class AuthFirstScreen extends StatefulWidget {
  const AuthFirstScreen({super.key});

  @override
  State<AuthFirstScreen> createState() => _AuthFirstScreenState();
}

class _AuthFirstScreenState extends State<AuthFirstScreen> {
  final _keyController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _onCheckKey() async {
    final key = _keyController.text.trim();
    if (key.isEmpty) {
      setState(() => _error = 'Введите API-ключ');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final provider = detectProvider(key);
      if (provider == ProviderType.unknown) {
        setState(
          () => _error = 'Неизвестный тип ключа. Поддерживаются ключи '
              'OpenRouter (sk-or-v1-) и VseGPT (sk-or-vv-)',
        );
        return;
      }

      // Проверяем ключ тестовым запросом к API.
      // Для OpenRouter также проверяется положительный баланс.
      await OpenRouterClient.validateApiKey(key, provider);

      // Ключ валиден: генерируем PIN и сохраняем их.
      final pin = generatePin();
      await DatabaseService().saveAuth(key, pin);

      if (!mounted) return;

      // Показываем PIN и затем открываем приложение.
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Ключ принят'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Ваш PIN для последующих входов:'),
              const SizedBox(height: 12),
              Text(
                pin,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 8,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Запомните его. При следующем входе нужно будет ввести этот PIN.',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Продолжить'),
            ),
          ],
        ),
      );

      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ChatScreen()),
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Авторизация')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Введите API-ключ',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Поддерживаются ключи OpenRouter (sk-or-v1-) и VseGPT (sk-or-vv-).',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _keyController,
              decoration: const InputDecoration(
                labelText: 'API-ключ',
                border: OutlineInputBorder(),
              ),
              obscureText: true,
            ),
            const SizedBox(height: 24),
            if (_error != null)
              Container(
                padding: const EdgeInsets.all(12),
                color: Colors.red.withOpacity(0.1),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _isLoading ? null : _onCheckKey,
              child: _isLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Проверить ключ и получить PIN'),
            ),
          ],
        ),
      ),
    );
  }
}
