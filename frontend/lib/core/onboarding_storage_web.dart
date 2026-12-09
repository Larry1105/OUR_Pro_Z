import 'package:web/web.dart' as web;

String _key(String userId) => 'pro_z_onboarding_step:$userId';

int? readSavedOnboardingStepImpl(String userId) {
  try {
    final raw = web.window.localStorage.getItem(_key(userId));
    return raw == null ? null : int.tryParse(raw);
  } catch (_) {
    return null;
  }
}

void saveOnboardingStepImpl(String userId, int step) {
  try {
    web.window.localStorage.setItem(_key(userId), '$step');
  } catch (_) {}
}

void clearSavedOnboardingStepImpl(String userId) {
  try {
    web.window.localStorage.removeItem(_key(userId));
  } catch (_) {}
}
