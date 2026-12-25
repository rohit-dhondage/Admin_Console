import 'package:admin_web/features/users/data/models/user_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AdminUserItem and BulkReassignResult parse defensively', () {
    final u = AdminUserItem.fromJson(<String, dynamic>{'unknown': 1});
    expect(u.id, '');
    expect(u.isSuspended, isFalse);

    final r = BulkReassignResult.fromJson(null);
    expect(r.reassignedCount, isNull);
  });
}
