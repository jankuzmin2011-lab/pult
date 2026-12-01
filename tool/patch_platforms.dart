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
  const perms = [
    'android.permission.INTERNET',
    'android.permission.ACCESS_NETWORK_STATE',
    'android.permission.ACCESS_WIFI_STATE',
    'android.permission.CHANGE_WIFI_MULTICAST_STATE',
  ];
  final manifestStart = s.indexOf('<manifest');
  final manifestEnd = s.indexOf('>', manifestStart) + 1;
  final toAdd = StringBuffer();
  for (final p in perms) {
    if (!s.contains('"$p"')) {
      toAdd.write('\n    <uses-permission android:name="$p"/>');
    }
  }
  s = s.substring(0, manifestEnd) + toAdd.toString() + s.substring(manifestEnd);
  if (!s.contains('usesCleartextTraffic')) {
    s = s.replaceFirst('<application', '<application\n        android:usesCleartextTraffic="true"');
  }
  s = s.replaceFirst(RegExp(r'android:label="[^"]*"'), 'android:label="Пульт"');
  f.writeAsStringSync(s);
  stdout.writeln('Android: OK');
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
	<key>NSBonjourServices</key>
	<array>
		<string>_androidtvremote2._tcp</string>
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
