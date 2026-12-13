const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
);
const backendBaseUrl = String.fromEnvironment(
  'KAINARA_API_BASE_URL',
  defaultValue: 'https://api.kainara.my.id',
);

bool get isSupabaseConfigured =>
    safeApiUri(Uri.tryParse(supabaseUrl)) && supabasePublishableKey.isNotEmpty;

bool safeApiUri(Uri? uri) =>
    uri != null &&
    uri.host.isNotEmpty &&
    uri.userInfo.isEmpty &&
    (uri.scheme == 'https' ||
        (uri.scheme == 'http' &&
            const {'localhost', '127.0.0.1', '::1'}.contains(uri.host)));
