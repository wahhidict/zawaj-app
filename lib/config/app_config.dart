class AppConfig {
  AppConfig._();

  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://tvylfueqtysgwroeoanm.supabase.co',
  );

  // Publishable key only. Never place a Supabase secret/service_role key in a mobile app.
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_NTMHzls_Th-t3vmvm_5M0w_w9Ws9zYY',
  );

  static const schema = 'zawaj';
  static const avatarBucket = 'avatars';
}
