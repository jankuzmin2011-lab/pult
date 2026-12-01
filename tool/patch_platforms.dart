// Дописывает нужные разрешения в файлы Android и iPhone после `flutter create .`
// Запуск: dart run tool/patch_platforms.dart
import 'dart:io';

void main() {
  _patchAndroid();
  _patchIos();
  stdout.writeln('Готово: разрешения добавлены.');
}

void _patchAndroid() {
  final f = File('android/app/src/main/AndroidManifest.xml');
  if (!f.existsSync()) {
    stdout.writeln('Нет папки android — пропускаю.');
    return;
  }
  var s = f.readAsStringSync();
  const perms = <String, String>{
    'android.permission.INTERNET': '',
    'android.permission.ACCESS_NETWORK_STATE': '',
    'android.permission.ACCESS_WIFI_STATE': '',
    'android.permission.CHANGE_WIFI_MULTICAST_STATE': '',
    'android.permission.TRANSMIT_IR': '',
    'android.permission.BLUETOOTH': ' android:maxSdkVersion="30"',
    'android.permission.BLUETOOTH_ADMIN': ' android:maxSdkVersion="30"',
    'android.permission.ACCESS_FINE_LOCATION': ' android:maxSdkVersion="30"',
    'android.permission.BLUETOOTH_CONNECT': '',
    'android.permission.BLUETOOTH_SCAN': ' android:usesPermissionFlags="neverForLocation"',
    'android.permission.BLUETOOTH_ADVERTISE': '',
  };
  final manifestStart = s.indexOf('<manifest');
  final manifestEnd = s.indexOf('>', manifestStart) + 1;
  final toAdd = StringBuffer();
  perms.forEach((p, extra) {
    if (!s.contains('"$p"')) {
      toAdd.write('\n    <uses-permission android:name="$p"$extra/>');
    }
  });
  for (final feature in ['android.hardware.consumerir', 'android.hardware.bluetooth']) {
    if (!s.contains('"$feature"')) {
      toAdd.write('\n    <uses-feature android:name="$feature" android:required="false"/>');
    }
  }
  s = s.substring(0, manifestEnd) + toAdd.toString() + s.substring(manifestEnd);
  if (!s.contains('usesCleartextTraffic')) {
    s = s.replaceFirst('<application', '<application\n        android:usesCleartextTraffic="true"');
  }
  s = s.replaceFirst(RegExp(r'android:label="[^"]*"'), 'android:label="Пульт"');
  f.writeAsStringSync(s);
  _replaceMainActivity();
  stdout.writeln('Android: OK');
}

/// Ставит свой MainActivity.kt (ИК-передатчик и Bluetooth-пульт).
void _replaceMainActivity() {
  final template = File('tool/android/MainActivity.kt');
  if (!template.existsSync()) return;
  File? target;
  for (final dir in ['android/app/src/main/kotlin', 'android/app/src/main/java']) {
    final d = Directory(dir);
    if (!d.existsSync()) continue;
    for (final e in d.listSync(recursive: true)) {
      if (e is File && (e.path.endsWith('MainActivity.kt') || e.path.endsWith('MainActivity.java'))) {
        target = e;
      }
    }
  }
  if (target == null) {
    stdout.writeln('MainActivity не найден!');
    exitCode = 1;
    return;
  }
  final original = target.readAsStringSync();
  final m = RegExp(r'^package\s+([\w.]+)', multiLine: true).firstMatch(original);
  final pkg = m?.group(1) ?? 'ee.homeremote.home_remote';
  final code = template.readAsStringSync().replaceFirst('PACKAGE_NAME', pkg);
  final out = File(target.path.replaceAll(RegExp(r'MainActivity\.(kt|java)$'), 'MainActivity.kt'));
  if (target.path.endsWith('.java')) target.deleteSync();
  out.writeAsStringSync(code);
  stdout.writeln('MainActivity: ${out.path} ($pkg)');
}

void _patchIos() {
  final f = File('ios/Runner/Info.plist');
  if (!f.existsSync()) {
    stdout.writeln('Нет папки ios — пропускаю.');
    return;
  }
  var s = f.readAsStringSync();
  s = s.replaceFirstMapped(
    RegExp(r'(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)'),
    (m) => '${m[1]}Пульт${m[2]}',
  );
  if (!s.contains('NSLocalNetworkUsageDescription')) {
    const extra = '''
	<key>NSLocalNetworkUsageDescription</key>
	<string>Нужно, чтобы найти телевизоры и проекторы в Wi-Fi и управлять ими.</string>
	<key>NSPhotoLibraryUsageDescription</key>
	<string>Чтобы показать твоё фото на телевизоре или проекторе.</string>
	<key>NSBonjourServices</key>
	<array>
		<string>_androidtvremote2._tcp</string>
		<string>_googlecast._tcp</string>
	</array>
	<key>NSAppTransportSecurity</key>
	<dict>
		<key>NSAllowsArbitraryLoads</key>
		<true/>
		<key>NSAllowsLocalNetworking</key>
		<true/>
	</dict>
''';
    final end = s.lastIndexOf('</dict>');
    s = s.substring(0, end) + extra + s.substring(end);
  }
  f.writeAsStringSync(s);
  stdout.writeln('iPhone: OK');
}
