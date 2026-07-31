import 'package:flutter_test/flutter_test.dart';
import 'package:reports_instagram/core/logging/redactor.dart';

void main() {
  test('redacts sensitive values in log strings', () {
    final redacted = Redactor.redact(
      'Cookie: sessionid=abc123; csrftoken=csrf123; ds_user_id=42; x-web-session-id=web123',
    );

    expect(redacted, contains('Cookie: [REDACTED]'));
    expect(redacted, contains('csrftoken=[REDACTED]'));
    expect(redacted, contains('ds_user_id=[REDACTED]'));
    expect(redacted, contains('x-web-session-id=[REDACTED]'));
    expect(redacted, isNot(contains('abc123')));
    expect(redacted, isNot(contains('csrf123')));
    expect(redacted, isNot(contains('web123')));
  });

  test('redacts sensitive header and cookie maps', () {
    final headers = Redactor.redactHeaders(<String, String>{
      'Cookie': 'sessionid=abc123; csrftoken=csrf123',
      'X-IG-WWW-Claim': 'claim123',
      'Accept': '*/*',
    });

    final cookies = Redactor.redactCookies(<String, String>{
      'sessionid': 'abc123',
      'csrftoken': 'csrf123',
      'mid': 'mid123',
    });

    expect(headers['Cookie'], Redactor.redacted);
    expect(headers['X-IG-WWW-Claim'], Redactor.redacted);
    expect(headers['Accept'], '*/*');
    expect(cookies['sessionid'], Redactor.redacted);
    expect(cookies['csrftoken'], Redactor.redacted);
    expect(cookies['mid'], 'mid123');
  });
}
