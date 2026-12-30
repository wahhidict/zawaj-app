class AppConfig {
  AppConfig._();

  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://ysyfbbzktxzbhhfmfker.supabase.co',
  );

  // Publishable key only. Never place a Supabase secret/service_role key in a mobile app.
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_8Rva_Jp12uUohCU3Ki-jkg_1upr5_eB',
  );

  static const schema = 'public';
  static const avatarBucket = 'avatars';
}
