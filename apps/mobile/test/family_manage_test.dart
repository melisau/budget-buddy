import 'package:budgetbuddy/features/common.dart';
import 'package:budgetbuddy/features/social_screens.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only accepted non-owner members can take over a group', () {
    final group = {
      'members': [
        {'userId': 'u1', 'role': 'owner', 'invitationStatus': 'accepted'},
        {'userId': 'u2', 'role': 'member', 'invitationStatus': 'accepted'},
        {'userId': null, 'role': 'member', 'invitationStatus': 'pending'},
        {'userId': 'u4', 'role': 'viewer', 'invitationStatus': 'accepted'},
      ],
    };
    expect(FamilyScreen.transferCandidates(group).map((m) => m['userId']), [
      'u2',
      'u4',
    ]);
  });

  test('a typed name may differ in letter case and spacing', () {
    expect(sameTyped(' yılmaz  AİLESİ', 'Yılmaz Ailesi'), isTrue);
    expect(sameTyped('YILMAZ AILESI', 'Yılmaz Ailesi'), isTrue);
    expect(sameTyped('Yılmaz', 'Yılmaz Ailesi'), isFalse);
    expect(sameTyped('', 'Yılmaz Ailesi'), isFalse);
  });
}
