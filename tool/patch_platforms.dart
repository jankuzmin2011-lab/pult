// Дописывает нужные разрешения в файлы Android и iPhone после `flutter create .`
// Запуск: dart run tool/patch_platforms.dart
import 'dart:io';

void main() {
  _patchAndroid();
  _patchGradle();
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
    'android.permission.VIBRATE': '',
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
  // Android 11+: без этого телефон «не видит» другие приложения (Epson iProjection).
  if (!s.contains('com.epson.iprojection')) {
    s = s.replaceFirst(
        '</manifest>',
        '    <queries>\n'
            '        <package android:name="com.epson.iprojection" />\n'
            '        <intent>\n'
            '            <action android:name="android.intent.action.MAIN" />\n'
            '            <category android:name="android.intent.category.LAUNCHER" />\n'
            '        </intent>\n'
            '    </queries>\n'
            '</manifest>');
  }
  // Настоящее «жидкое стекло»: Impeller + Flutter GPU.
  if (!s.contains('EnableFlutterGPU')) {
    s = s.replaceFirst(
        '</application>',
        '    <meta-data android:name="io.flutter.embedding.android.EnableImpeller" android:value="true" />\n'
            '        <meta-data android:name="io.flutter.embedding.android.EnableFlutterGPU" android:value="true" />\n'
            '    </application>');
  }
  f.writeAsStringSync(s);
  _replaceMainActivity();
  _installIcons();
  _installQuickPower();
  stdout.writeln('Android: OK');
}

/// Отключает «lint» при сборке релиза (он падает внутри чужих библиотек).
void _patchGradle() {
  for (final name in ['android/app/build.gradle.kts', 'android/app/build.gradle']) {
    final f = File(name);
    if (!f.existsSync()) continue;
    var s = f.readAsStringSync();
    if (s.contains('checkReleaseBuilds')) continue;
    final kts = name.endsWith('.kts');
    final block = kts
        ? 'android {\n    lint {\n        checkReleaseBuilds = false\n        abortOnError = false\n    }'
        : 'android {\n    lint {\n        checkReleaseBuilds false\n        abortOnError false\n    }';
    s = s.replaceFirst(RegExp(r'android\s*\{'), block);
    f.writeAsStringSync(s);
    stdout.writeln('Gradle (app): lint выключен');
  }
  for (final name in ['android/build.gradle.kts', 'android/build.gradle']) {
    final f = File(name);
    if (!f.existsSync()) continue;
    final s = f.readAsStringSync();
    if (s.contains('lintVital')) continue;
    final kts = name.endsWith('.kts');
    final add = kts
        ? '\nsubprojects {\n    tasks.configureEach {\n        if (name.contains("lintVital")) {\n            enabled = false\n        }\n    }\n}\n'
        : '\nsubprojects {\n    tasks.configureEach { t ->\n        if (t.name.contains("lintVital")) {\n            t.enabled = false\n        }\n    }\n}\n';
    f.writeAsStringSync(s + add);
    stdout.writeln('Gradle (все модули): lintVital выключен');
  }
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
  // Остальные Kotlin-файлы (плитка в шторке, виджет) — рядом, в тот же пакет.
  for (final e in Directory('tool/android').listSync().whereType<File>()) {
    final name = e.uri.pathSegments.last;
    if (!name.endsWith('.kt') || name == 'MainActivity.kt') continue;
    File('${out.parent.path}/$name').writeAsStringSync(e.readAsStringSync().replaceFirst('PACKAGE_NAME', pkg));
    stdout.writeln('Kotlin: $name');
  }
}

/// Плитка «Пульт» в шторке и виджет с кнопкой питания: разметка, картинки, манифест.
void _installQuickPower() {
  const res = 'android/app/src/main/res';
  void put(String path, String text) {
    final f = File('$res/$path');
    f.parent.createSync(recursive: true);
    f.writeAsStringSync(text);
  }

  put('drawable/pult_tile.xml', '''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path
        android:fillColor="#FFFFFFFF"
        android:pathData="M13,3h-2v10h2L13,3zM17.83,5.17l-1.42,1.42C17.99,7.86 19,9.81 19,12c0,3.87 -3.13,7 -7,7s-7,-3.13 -7,-7c0,-2.19 1.01,-4.14 2.58,-5.42L6.17,5.17C4.23,6.82 3,9.26 3,12c0,4.97 4.03,9 9,9s9,-4.03 9,-9c0,-2.74 -1.23,-5.18 -3.17,-6.83z" />
</vector>
''');
  put('drawable/pult_widget_bg.xml', '''<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <corners android:radius="28dp" />
    <gradient android:angle="270" android:startColor="#FF24252C" android:endColor="#FF0B0B0E" />
    <stroke android:width="1dp" android:color="#24FFFFFF" />
</shape>
''');
  put('drawable/pult_widget_btn.xml', '''<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="oval">
    <solid android:color="#FFE5484D" />
</shape>
''');
  put('layout/pult_widget.xml', '''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/pult_widget_root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="@drawable/pult_widget_bg"
    android:gravity="center"
    android:orientation="vertical"
    android:padding="12dp">

    <ImageView
        android:layout_width="58dp"
        android:layout_height="58dp"
        android:background="@drawable/pult_widget_btn"
        android:contentDescription="Питание"
        android:padding="15dp"
        android:src="@drawable/pult_tile" />

    <TextView
        android:id="@+id/pult_widget_name"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:layout_marginTop="8dp"
        android:ellipsize="end"
        android:maxLines="1"
        android:text="Пульт"
        android:textColor="#FFFFFFFF"
        android:textSize="13sp" />
</LinearLayout>
''');
  put('xml/pult_widget_info.xml', '''<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:initialLayout="@layout/pult_widget"
    android:previewLayout="@layout/pult_widget"
    android:minWidth="110dp"
    android:minHeight="110dp"
    android:targetCellWidth="2"
    android:targetCellHeight="2"
    android:resizeMode="horizontal|vertical"
    android:updatePeriodMillis="0"
    android:widgetCategory="home_screen" />
''');

  final f = File('android/app/src/main/AndroidManifest.xml');
  if (!f.existsSync()) return;
  var s = f.readAsStringSync();
  if (!s.contains('PowerWidget')) {
    s = s.replaceFirst(
        '</application>',
        '    <receiver android:name=".PowerWidget" android:exported="true" android:label="Пульт: питание">\n'
            '            <intent-filter>\n'
            '                <action android:name="android.appwidget.action.APPWIDGET_UPDATE" />\n'
            '            </intent-filter>\n'
            '            <meta-data android:name="android.appwidget.provider" android:resource="@xml/pult_widget_info" />\n'
            '        </receiver>\n'
            '        <service android:name=".PowerTile" android:exported="true" android:label="Пульт"\n'
            '            android:icon="@drawable/pult_tile"\n'
            '            android:permission="android.permission.BIND_QUICK_SETTINGS_TILE">\n'
            '            <intent-filter>\n'
            '                <action android:name="android.service.quicksettings.action.QS_TILE" />\n'
            '            </intent-filter>\n'
            '        </service>\n'
            '    </application>');
    f.writeAsStringSync(s);
  }
  stdout.writeln('Шторка и виджет: OK');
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


/// Смешная иконка приложения (пульт с глазами) вместо стандартной иконки Flutter.
void _installIcons() {
  const res = 'android/app/src/main/res';
  for (final d in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
    final from = Directory('assets/launcher/mipmap-$d');
    if (!from.existsSync()) continue;
    final to = Directory('$res/mipmap-$d')..createSync(recursive: true);
    for (final f in from.listSync().whereType<File>()) {
      f.copySync('${to.path}/${f.uri.pathSegments.last}');
    }
  }
  final any = Directory('$res/mipmap-anydpi-v26')..createSync(recursive: true);
  File('${any.path}/ic_launcher.xml').writeAsStringSync(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@mipmap/ic_launcher_background" />\n'
    '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
    '</adaptive-icon>\n',
  );
}
