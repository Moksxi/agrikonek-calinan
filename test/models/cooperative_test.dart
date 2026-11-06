import 'package:agrikonek_calinan/models/cooperative.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Cooperative (Figure 3.4)', () {
    test('writes exactly the fields the rules accept', () {
      const c = Cooperative(cooperativeId: '', name: '  Calinan Coop ');
      expect(c.toMap().keys.toSet(), {'name', 'barangay', 'createdAt'});
      expect(c.toMap()['name'], 'Calinan Coop');
    });
  });
}
