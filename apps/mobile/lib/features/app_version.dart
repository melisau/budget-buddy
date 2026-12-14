import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n.dart';
import '../core/links.dart';
import 'common.dart';
import 'plan_math.dart';

/// Flutter sets these from `--build-name` and `--build-number` at build time.
const appBuildName = String.fromEnvironment('FLUTTER_BUILD_NAME');
const appBuildNumber = String.fromEnvironment('FLUTTER_BUILD_NUMBER');

int get appBuild => int.tryParse(appBuildNumber) ?? 0;

/// "1.1.0 (100)" for a release build.
String appVersionText() => appBuildName.isEmpty
    ? tx('Geliştirme sürümü', 'Development build', 'Entwicklungsversion')
    : '$appBuildName ($appBuildNumber)';

/// True when the server knows a newer Play build than this one.
bool needsUpdate(Object? latestBuild, int build) =>
    build > 0 && asNum(latestBuild).toInt() > build;

final playStoreLink = Uri.https('play.google.com', '/store/apps/details', {
  'id': 'com.melisauyar.budgetbuddy',
});

/// A card on the home screen when a newer version is on Google Play, so web
/// changes reach the phone too. Shows nothing on error or when up to date.
class UpdateNotice extends ConsumerWidget {
  const UpdateNotice({super.key, this.installedBuild});

  /// This install's build number; [appBuild] when null (tests pass one).
  final int? installedBuild;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(pageProvider('app-version')).value;
    if (info == null || !needsUpdate(info['latestBuild'], installedBuild ?? appBuild)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: ListTile(
          leading: const Icon(Icons.system_update_outlined),
          title: Text(
            tx(
              'Yeni sürüm hazır',
              'A new version is ready',
              'Eine neue Version ist da',
            ),
          ),
          subtitle: Text(
            tx(
              'Son yenilikler için uygulamayı güncelle.',
              'Update the app to get the latest changes.',
              'Aktualisiere die App für die neuesten Änderungen.',
            ),
          ),
          trailing: TextButton(
            onPressed: () => openLink(context, playStoreLink),
            child: Text(tx('Güncelle', 'Update', 'Aktualisieren')),
          ),
        ),
      ),
    );
  }
}
