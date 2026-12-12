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
  static const int questionsPerSection = 24;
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
