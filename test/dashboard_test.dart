import 'package:admin_web/features/dashboard/data/models/dashboard_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AdminDashboardSummary parses empty, map, and list shapes defensively', () {
    final empty = AdminDashboardSummary.fromJson(null);
    expect(empty.pendingTotal, isNull);
    expect(empty.pendingByType, isEmpty);
    expect(empty.lastJobStatus, isNull);

    final fromMap = AdminDashboardSummary.fromJson(<String, dynamic>{
      'pendingTotal': 5,
      'pendingByType': {'DEVOTEE_REGISTRATION': 3},
      'lastJob': {'name': 'lock', 'status': 'SUCCEEDED'},
      'ignoredField': 'ok',
    });
    expect(fromMap.pendingTotal, 5);
    expect(fromMap.pendingByType.single.type, 'DEVOTEE_REGISTRATION');
    expect(fromMap.pendingByType.single.count, 3);
    expect(fromMap.lastJobName, 'lock');
    expect(fromMap.lastJobStatus, 'SUCCEEDED');
  });
}
