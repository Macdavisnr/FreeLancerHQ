import 'package:flutter_test/flutter_test.dart';
import 'package:freelancehq_mobile/features/auth/user.dart';

void main() {
  test('User.fromJson reads the fields /api/auth/me returns', () {
    final user = User.fromJson({
      'id': '7b6f0c1e-0000-4000-8000-000000000000',
      'name': 'Ada',
      'email': 'ada@example.com',
      'title': null,
      'phone': null,
      'bio': null,
      'emailVerified': true,
      'phoneVerified': false,
      'createdAt': '2026-01-01T00:00:00.000Z',
    });
    expect(user.name, 'Ada');
    expect(user.emailVerified, isTrue);
    expect(user.phone, isNull);
  });
}
