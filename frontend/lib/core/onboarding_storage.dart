import 'onboarding_storage_stub.dart'
    if (dart.library.js_interop) 'onboarding_storage_web.dart';

int? readSavedOnboardingStep(String userId) =>
    readSavedOnboardingStepImpl(userId);

void saveOnboardingStep(String userId, int step) =>
    saveOnboardingStepImpl(userId, step);

void clearSavedOnboardingStep(String userId) =>
    clearSavedOnboardingStepImpl(userId);
