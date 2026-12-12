const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
const backendBaseUrl = String.fromEnvironment(
  'KAINARA_API_BASE_URL',
  defaultValue: 'http://10.0.2.2:5000',
);

bool get isSupabaseConfigured =>
    supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
