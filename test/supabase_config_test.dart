import 'package:flutter_test/flutter_test.dart';
import 'package:plug_map/data/supabase_config.dart';

void main() {
  test('keeps bare project URL', () {
    expect(
      SupabaseConfig.normalizeProjectUrl('https://abc.supabase.co'),
      'https://abc.supabase.co',
    );
  });

  test('strips rest v1 and trailing slash', () {
    expect(
      SupabaseConfig.normalizeProjectUrl('https://abc.supabase.co/rest/v1/'),
      'https://abc.supabase.co',
    );
  });

  test('strips auth v1', () {
    expect(
      SupabaseConfig.normalizeProjectUrl('https://abc.supabase.co/auth/v1'),
      'https://abc.supabase.co',
    );
  });
}
