import 'package:admin_web/features/centres/data/models/centre_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AdminCentreItem parses defensively', () {
    final empty = AdminCentreItem.fromJson(<String, dynamic>{'extra': true});
    expect(empty.id, '');
    expect(empty.active, isTrue);
    expect(empty.resolvedHasHeadPreacher, isFalse);

    final full = AdminCentreItem.fromJson(<String, dynamic>{
      'id': 'c-1',
      'code': 'GGD',
      'name': 'GGD VOICE',
      'headPreacherId': 'p-1',
    });
    expect(full.resolvedHasHeadPreacher, isTrue);
  });
}
