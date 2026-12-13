/// Central app configuration. App-wide values flow through here.
class AppConfig {
  AppConfig._();

  static const String packageName = 'com.roidnet.quduratprep';
  static const String packageSuffix = 'quduratprep';
  static const String appNameEn = 'Qudurat: GAT Practice';
  static const String appNameAr = 'قدرات: تدريب واختبارات';
  static const String developerName = 'RoidNet';

  /// No ads anywhere in this app.
  static const bool adsEnabled = false;

  /// Study app: the independence note is shown before first use.
  static const bool needsDisclaimer = true;

  /// Free tier: questions per day and full mock exams before the subscription.
  static const int freeQuestionsPerDay = 20;
  static const int freeMockExams = 1;

  /// Real exam shape (ETEC guide): 5 sections of 24 questions, 125 minutes.
  static const int mockSections = 5;

  /// The real exam has 24 questions in each of its five sections. The emulator
  /// walk builds with a shorter section so it can drive the whole mock - the
  /// section break, every section and the results screen - inside one job,
  /// without answering 120 questions to reach them. A release build never sets
  /// this, so it is always 24.
  static const int questionsPerSection =
      int.fromEnvironment('QUESTIONS_PER_SECTION', defaultValue: 24);

  /// The emulator walk draws a mock and photographs it, so the same questions
  /// have to come up on every run or two builds' frames cannot be compared: the
  /// scores, the mistakes list and the cards all change with the draw. A release
  /// build leaves this at zero and draws a fresh sitting each time.
  static const int mockSeed = int.fromEnvironment('MOCK_SEED', defaultValue: 0);
  static const int sectionSeconds = 25 * 60;

  static String get website => 'https://roidnet.com/?utm_source=$packageSuffix';
  static String get playStoreUrl =>
      'https://play.google.com/store/apps/details?id=$packageName&utm_source=$packageSuffix';
  static String get privacyPolicyUrl =>
      'https://roidnet.com/links/app-privacy.html?utm_source=$packageSuffix';
  static String get termsOfUseUrl =>
      'https://roidnet.com/links/app-terms.html?utm_source=$packageSuffix';
  static String get ourAppsUrl =>
      'https://roidnet.com/links/apps.html?utm_source=$packageSuffix';
  static String get whatsappChannelUrl =>
      'https://roidnet.com/l/wa-channel/?utm_source=$packageSuffix';
  static const String supportEmail = 'info@roidnet.com';
}
