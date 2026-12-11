import 'package:flutter_test/flutter_test.dart';
import 'package:vello/src/data/auth_gateway.dart';

void main() {
  const base = 'https://bysglixtizymdgcxnuhl.supabase.co/auth/v1/verify';

  test('reads the token from a Supabase email link', () {
    expect(
      emailLinkToken('$base?token=abc123&type=magiclink&redirect_to=https://x.y/'),
      'abc123',
    );
    expect(emailLinkToken('  $base?type=signup&token=t9  '), 't9');
  });

  test('rejects anything else', () {
    expect(emailLinkToken(''), isNull);
    expect(emailLinkToken('hello'), isNull);
    expect(emailLinkToken('https://evil.example/?token=abc'), isNull);
    expect(emailLinkToken('$base?type=magiclink'), isNull);
    expect(emailLinkToken('$base?token=pkce_abc&type=magiclink'), isNull);
  });
}
