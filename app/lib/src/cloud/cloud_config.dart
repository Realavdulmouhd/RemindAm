/// Cloud settings supplied at build time with --dart-define. All of these
/// are public values: the Supabase project URL, its publishable key and
/// Google OAuth client IDs. No secret is ever compiled into the app.
///
/// When [isConfigured] is false the app runs as a local book and says that
/// the owner account is not available in this build.
class CloudConfig {
  const CloudConfig({
    required this.supabaseUrl,
    required this.publishableKey,
    required this.googleWebClientId,
    required this.googleIosClientId,
    required this.statementBaseUrl,
  });

  factory CloudConfig.fromEnvironment() => CloudConfig(
    supabaseUrl: const String.fromEnvironment('SUPABASE_URL'),
    publishableKey: const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
    googleWebClientId: const String.fromEnvironment('GOOGLE_WEB_CLIENT_ID'),
    googleIosClientId: const String.fromEnvironment('GOOGLE_IOS_CLIENT_ID'),
    statementBaseUrl: statementBaseOrDefault(
      const String.fromEnvironment('STATEMENT_BASE_URL'),
    ),
  );

  static const defaultStatementBaseUrl = 'https://remindam.pages.dev/s/';

  /// CI always passes STATEMENT_BASE_URL, empty when the repository variable
  /// is unset; an empty value means the default page.
  static String statementBaseOrDefault(String value) =>
      value.trim().isEmpty ? defaultStatementBaseUrl : value.trim();

  final String supabaseUrl;
  final String publishableKey;

  /// The Web client ID: Supabase verifies Google ID tokens against it.
  final String googleWebClientId;

  /// Needed only on iOS, together with its URL scheme in Info.plist.
  final String googleIosClientId;
  final String statementBaseUrl;

  bool get isConfigured =>
      supabaseUrl.isNotEmpty &&
      publishableKey.isNotEmpty &&
      googleWebClientId.isNotEmpty;
}
