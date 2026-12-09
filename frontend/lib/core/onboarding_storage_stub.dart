final _memorySteps = <String, int>{};

int? readSavedOnboardingStepImpl(String userId) => _memorySteps[userId];

void saveOnboardingStepImpl(String userId, int step) {
  _memorySteps[userId] = step;
}

void clearSavedOnboardingStepImpl(String userId) {
  _memorySteps.remove(userId);
}
