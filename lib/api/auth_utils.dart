import 'dart:math';

enum ProviderType { openRouter, vseGpt, unknown }

ProviderType detectProvider(String key) {
  if (key.startsWith('sk-or-v1-')) return ProviderType.openRouter;
  if (key.startsWith('sk-or-vv-')) return ProviderType.vseGpt;
  return ProviderType.unknown;
}

String generatePin() {
  final random = Random.secure();
  return (random.nextInt(10000)).toString().padLeft(4, '0');
}
