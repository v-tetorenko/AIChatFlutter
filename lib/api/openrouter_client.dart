// Import JSON library
import 'dart:convert';

// Import HTTP client
import 'package:http/http.dart' as http;
// Import Flutter core classes
import 'package:flutter/foundation.dart';
// Import package for working with .env files
import 'package:flutter_dotenv/flutter_dotenv.dart';

// Импорт утилит для определения провайдера
import 'auth_utils.dart';

/// Клиент для работы с API OpenRouter или VseGPT.
/// Ключ и провайдер задаются при создании (после авторизации).
class OpenRouterClient {
  // API ключ для авторизации
  final String apiKey;
  // Тип провайдера
  final ProviderType provider;
  // Базовый URL API
  final String baseUrl;
  // Заголовки HTTP запросов
  final Map<String, String> headers;

  OpenRouterClient({required String apiKey, required ProviderType provider})
      : apiKey = apiKey,
        provider = provider,
        baseUrl = provider == ProviderType.openRouter
            ? 'https://openrouter.ai/api/v1'
            : 'https://api.vsegpt.ru/v1',
        headers = {
          'Authorization': 'Bearer $apiKey',
          'Content-Type': 'application/json',
          'X-Title': 'AI Chat Flutter',
        };

  // Метод получения списка доступных моделей
  Future<List<Map<String, dynamic>>> getModels() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/models'),
        headers: headers,
      );

      if (kDebugMode) {
        print('Models response status: ${response.statusCode}');
        print('Models response body: ${response.body}');
      }

      if (response.statusCode == 200) {
        final modelsData = json.decode(response.body);
        if (modelsData['data'] != null) {
          return (modelsData['data'] as List)
              .map(
                (model) => {
                  'id': model['id'] as String,
                  'name': (() {
                    try {
                      return utf8.decode((model['name'] as String).codeUnits);
                    } catch (e) {
                      final cleaned = (model['name'] as String).replaceAll(
                        RegExp(r'[^\x00-\x7F]'),
                        '',
                      );
                      return utf8.decode(cleaned.codeUnits);
                    }
                  })(),
                  'pricing': {
                    'prompt': model['pricing']['prompt'] as String,
                    'completion': model['pricing']['completion'] as String,
                  },
                  'context_length': (model['context_length'] ??
                          model['top_provider']['context_length'] ??
                          0)
                      .toString(),
                },
              )
              .toList();
        }
        throw Exception('Invalid API response format');
      } else {
        return _defaultModels();
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error getting models: $e');
      }
      return _defaultModels();
    }
  }

  List<Map<String, dynamic>> _defaultModels() {
    return [
      {'id': 'deepseek-coder', 'name': 'DeepSeek'},
      {'id': 'claude-3-sonnet', 'name': 'Claude 3.5 Sonnet'},
      {'id': 'gpt-3.5-turbo', 'name': 'GPT-3.5 Turbo'},
    ];
  }

  // Метод отправки сообщения через API
  Future<Map<String, dynamic>> sendMessage(String message, String model) async {
    try {
      final data = {
        'model': model,
        'messages': [
          {'role': 'user', 'content': message},
        ],
        'max_tokens': int.parse(dotenv.env['MAX_TOKENS'] ?? '1000'),
        'temperature': double.parse(dotenv.env['TEMPERATURE'] ?? '0.7'),
        'stream': false,
      };

      if (kDebugMode) {
        print('Sending message to API: ${json.encode(data)}');
      }

      final response = await http.post(
        Uri.parse('$baseUrl/chat/completions'),
        headers: headers,
        body: json.encode(data),
      );

      if (kDebugMode) {
        print('Message response status: ${response.statusCode}');
        print('Message response body: ${response.body}');
      }

      if (response.statusCode == 200) {
        final responseData = json.decode(utf8.decode(response.bodyBytes));
        return responseData;
      } else if (response.statusCode == 401) {
        return {'error': 'Ошибка авторизации. Проверьте API-ключ'};
      } else if (response.statusCode == 403) {
        return {'error': 'Нет доступа к модели или лимит исчерпан'};
      } else {
        try {
          final errorData = json.decode(utf8.decode(response.bodyBytes));
          return {
            'error': errorData['error']?['message'] ??
                errorData['message'] ??
                errorData.toString(),
          };
        } catch (_) {
          return {'error': utf8.decode(response.bodyBytes)};
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error sending message: $e');
      }
      return {'error': e.toString()};
    }
  }

  // Метод форматирования цен
  String formatPricing(double pricing) {
    try {
      if (baseUrl.contains('vsegpt.ru')) {
        return '${pricing.toStringAsFixed(3)}₽/K';
      } else {
        return '\$${(pricing * 1000000).toStringAsFixed(3)}/M';
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error formatting pricing: $e');
      }
      return '0.00';
    }
  }

  /// ------------------------------------------------------------------
  /// Проверка ключа для экрана авторизации.
  /// Для OpenRouter дополнительно проверяет статус ключа через /auth/key
  /// (disabled, label, limit, usage).
  /// Для VseGPT достаточно валидного ответа на /v1/models (200).
  /// ------------------------------------------------------------------
  static Future<void> validateApiKey(
    String apiKey,
    ProviderType provider,
  ) async {
    final headers = {
      'Authorization': 'Bearer $apiKey',
      'Content-Type': 'application/json',
    };

    try {
      // 1. Проверяем валидность ключа запросом моделей
      final modelsUrl = provider == ProviderType.openRouter
          ? Uri.parse('https://openrouter.ai/api/v1/models')
          : Uri.parse('https://api.vsegpt.ru/v1/models');

      final modelsResponse =
          await http.get(modelsUrl, headers: headers).timeout(
                const Duration(seconds: 10),
                onTimeout: () =>
                    throw Exception('Превышено время ожидания ответа сервера'),
              );

      if (modelsResponse.statusCode == 401) {
        throw Exception('Ошибка авторизации. Проверьте API-ключ');
      }
      if (modelsResponse.statusCode == 403) {
        throw Exception('Нет доступа к модели или лимит исчерпан');
      }
      if (modelsResponse.statusCode == 404) {
        throw Exception('Эндпоинт API не найден (ошибка 404).');
      }
      if (modelsResponse.statusCode != 200) {
        try {
          final errorData = json.decode(modelsResponse.body);
          final errorMsg = errorData['error']?['message'] ??
              errorData['message'] ??
              modelsResponse.body;
          throw Exception('Ошибка API: $errorMsg');
        } catch (e) {
          if (e is Exception && e.toString().startsWith('Ошибка API:')) {
            rethrow;
          }
          throw Exception('Ошибка API: код ${modelsResponse.statusCode}');
        }
      }

      // 2. Для OpenRouter проверяем статус ключа через /auth/key
      if (provider == ProviderType.openRouter) {
        final keyUrl = Uri.parse('https://openrouter.ai/api/v1/auth/key');
        final keyResponse = await http.get(keyUrl, headers: headers).timeout(
              const Duration(seconds: 10),
              onTimeout: () => throw Exception(
                  'Превышено время ожидания при проверке ключа'),
            );

        if (keyResponse.statusCode == 200) {
          try {
            final keyData = json.decode(keyResponse.body);
            final data = keyData['data'];
            if (data == null) {
              throw Exception(
                  'Не удалось проверить статус ключа. Попробуйте позже.');
            }
            // Ключ активен — проверяем, не заблокирован ли он
            final isDisabled = data['disabled'] == true;
            if (isDisabled) {
              throw Exception(
                  'Ваш API-ключ OpenRouter отключён. Проверьте ключ в личном кабинете.');
            }
            // Логируем информацию о ключе для отладки
            if (kDebugMode) {
              print('OpenRouter key valid. Label: ${data['label']}, '
                  'Limit: ${data['limit']}, Usage: ${data['usage']}');
            }
          } catch (e) {
            if (e is Exception &&
                (e.toString().startsWith('Ваш API-ключ') ||
                    e.toString().startsWith('Не удалось проверить'))) {
              rethrow;
            }
            throw Exception(
                'Не удалось проверить статус ключа. Попробуйте позже.');
          }
        } else if (keyResponse.statusCode == 401 ||
            keyResponse.statusCode == 403) {
          throw Exception(
              'API-ключ OpenRouter недействителен (ошибка ${keyResponse.statusCode}).');
        } else {
          // Если эндпоинт ключа вернул другую ошибку — не блокируем вход,
          // т.к. ключ уже подтверждён через /models.
          debugPrint(
              '⚠ Статус ключа OpenRouter не проверен (код ${keyResponse.statusCode})');
        }
      }
      // VseGPT: дополнительная проверка не требуется, ключ уже валиден
    } on http.ClientException catch (e) {
      throw Exception('Сетевая ошибка при проверке ключа: ${e.message}');
    }
  }
}
