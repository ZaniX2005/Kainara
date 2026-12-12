const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
const backendBaseUrl = String.fromEnvironment(
  'KAINARA_API_BASE_URL',
  defaultValue: 'https://api.kainara.my.id',
);

bool get isSupabaseConfigured =>
    supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
