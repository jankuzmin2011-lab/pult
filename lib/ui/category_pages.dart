// Три простые вкладки: Проекторы, Телевизоры, Телефоны.
// В каждой: мои устройства, «добавить» по марке и приколы.
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../drivers/driver.dart';
import '../drivers/ir_driver.dart';
import '../fun/fun.dart';
import '../ir/ir.dart';
import '../models.dart';
import '../phone/receiver_screen.dart';
import '../screen/extra_fun.dart';
import '../screen/show_screen.dart';
import '../screen/sounds.dart';
import '../util/phone.dart';
import '../util/scanner.dart';
import 'bt_setup_screen.dart';
import 'drivers_factory.dart';
import 'epson_screen.dart';
import 'home_pages.dart';
import 'ir_calibrate.dart';
import 'ir_setup_screen.dart';
import 'kit.dart';
import 'roulette.dart';

enum Cat { projector, tv, phone }

extension CatX on Cat {
  String get title => switch (this) {
        Cat.projector => 'Проекторы',
        Cat.tv => 'Телевизоры',
        Cat.phone => 'Телефоны',
      };

  bool has(Device d) => switch (this) {
        Cat.projector => d.isProjector,
        Cat.phone => d.type == DeviceType.phone,
        Cat.tv => !d.isProjector && d.type != DeviceType.phone,
      };

  bool hasFound(FoundDevice f) => switch (this) {
        Cat.projector => f.type.isWifiProjector,
        Cat.phone => f.type == DeviceType.phone,
        Cat.tv => !f.type.isWifiProjector && f.type != DeviceType.phone,
      };
}

/// Добавить ИК-пульт марки (все варианты кодов) — без настройки.
Future<void> addIrBrand(BuildContext context, String kind, String brand) async {
  if (!await IrBlaster.available()) {
    if (context.mounted) snack(context, 'В этом телефоне нет ИК-передатчика — выберите Wi-Fi');
    return;
  }
  final id = '$kind|$brand|smart';
  Device? d;
  for (final x in Storage.instance.devices) {
    if (x.extra['irRemote'] == id) d = x;
  }
  if (d == null) {
    d = Device(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: brand,
      ip: '',
      type: DeviceType.ir,
      extra: {'irRemote': id, 'irKind': kind, 'brand': brand},
    );
    await Storage.instance.add(d);
    Storage.instance.log('➕', 'Добавлено: $brand (ИК)');
    Haptics.success();
    if (context.mounted) Confetti.burst(context);
  }
  if (context.mounted) await openDevice(context, d);
}

Future<void> _addAndOpen(BuildContext context, Device? d) async {
  if (d == null || !context.mounted) return;
  await Storage.instance.add(d);
  Storage.instance.log('➕', 'Добавлено: ${d.name}');
  Haptics.success();
  if (context.mounted) Confetti.burst(context);
  if (context.mounted) await openDevice(context, d);
}

Future<void> _push(BuildContext context, Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

/// Шторка с вариантами.
Future<void> _sheet(BuildContext context, String title, List<Widget> cells) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Pal.sheet,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Pal.r(28)))),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(width: 36, height: 5, decoration: BoxDecoration(color: Pal.surface3, borderRadius: BorderRadius.circular(Pal.r(3)))),
            ),
            const SizedBox(height: 14),
            Text(title, style: T.title),
            const SizedBox(height: 12),
            Group(children: cells),
          ],
        ),
      ),
    ),
  );
}

/// «Вывести экран телефона на проектор/ТВ».
Future<void> showCastSheet(BuildContext context) {
  return _sheet(context, 'Показать экран телефона', [
    Cell(
      icon: Icons.cast_connected_rounded,
      color: Pal.accent,
      title: 'Epson iProjection',
      onTap: () async {
        Navigator.pop(context);
        final ok = await Phone.openApp('com.epson.iprojection', match: 'iprojection');
        if (!ok && context.mounted) snack(context, 'iProjection не открылся');
      },
    ),
    Cell(
      icon: Icons.screen_share_rounded,
      color: Pal.green,
      title: 'Трансляция Xiaomi',
      onTap: () {
        Navigator.pop(context);
        Phone.openCastSettings();
      },
    ),
  ]);
}

class CategoryPage extends StatefulWidget {
  const CategoryPage({super.key, required this.cat});
  final Cat cat;

  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage> {
  final PageController _cards = PageController(viewportFraction: 0.92);
  final ScrollController _scroll = ScrollController();
  final AudioPlayer _audio = AudioPlayer();
  final Random _rnd = Random();
  int _page = 0;

  Cat get cat => widget.cat;

  @override
  void initState() {
    super.initState();
    Storage.instance.rev.addListener(_changed);
    NetScan.instance.scan();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    Storage.instance.rev.removeListener(_changed);
    _cards.dispose();
    _scroll.dispose();
    _audio.dispose();
    super.dispose();
  }

  List<Device> get _devices {
    final list = Storage.instance.devices.where(cat.has).toList();
    final last = Storage.instance.lastDeviceId;
    list.sort((a, b) => (a.id == last ? 0 : 1).compareTo(b.id == last ? 0 : 1));
    return list;
  }

  // ---------- добавить ----------

  void _brand(String brand) {
    final kind = cat == Cat.projector ? 'projector' : 'tv';
    _sheet(context, brand, [
      Cell(
        icon: Icons.settings_remote_rounded,
        color: Pal.red,
        title: 'ИК — навести телефон',
        trailing: const Pill('надёжно', color: Pal.green),
        chevron: false,
        onTap: () {
          Navigator.pop(context);
          addIrBrand(context, kind, brand);
        },
      ),
      Cell(
        icon: Icons.wifi_rounded,
        color: Pal.accent,
        title: 'Wi-Fi',
        onTap: () async {
          Navigator.pop(context);
          if (brand == 'Epson') {
            final d = await Navigator.of(context).push<Device>(MaterialPageRoute(builder: (_) => const EpsonSetupScreen()));
            if (context.mounted) await _addAndOpen(context, d);
          } else {
            await connectFlow(context);
          }
        },
      ),
    ]);
  }

  Future<void> _otherBrand() async {
    final d = await Navigator.of(context).push<Device>(MaterialPageRoute(builder: (_) => const IrSetupScreen()));
    if (mounted) await _addAndOpen(context, d);
  }

  /// Подобрать ИК-пульт перебором (проектор сам покажет, какой код подошёл).
  Future<void> _autoFind([String kind = 'projector']) async {
    final d = await Navigator.of(context).push<Device>(
      MaterialPageRoute(builder: (_) => IrUniversalScreen(kind: kind)),
    );
    if (mounted) await _addAndOpen(context, d);
  }

  Future<void> _bt() async {
    final d = await Navigator.of(context).push<Device>(MaterialPageRoute(builder: (_) => const BtSetupScreen()));
    if (mounted) await _addAndOpen(context, d);
  }

  List<Widget> _addTiles() {
    Widget brand(String name, Color c) => _BrandTile(name: name, color: c, onTap: () => _brand(name));
    switch (cat) {
      case Cat.projector:
        // Проекторы — сразу ИК-пульт марки, без настроек.
        Widget ir(String name, Color c) =>
            _BrandTile(name: name, color: c, onTap: () => addIrBrand(context, 'projector', name));
        return [
          ir('Epson', Pal.accent),
          ir('NEC', Pal.indigo),
          ir('BenQ', Pal.purple),
          ir('Optoma', Pal.cyan),
          ir('Acer', Pal.green),
          ir('ViewSonic', Pal.orange),
          ir('Sony', Pal.pink),
          ir('Panasonic', Pal.accent),
          _BrandTile(name: 'Автоподбор', icon: Icons.auto_fix_high_rounded, color: Pal.green, onTap: () => _autoFind('projector')),
          _BrandTile(name: 'Другая', icon: Icons.more_horiz_rounded, color: Pal.muted, onTap: _otherBrand),
        ];
      case Cat.tv:
        return [
          brand('Xiaomi', Pal.orange),
          brand('Samsung', Pal.accent),
          brand('LG', Pal.pink),
          brand('Sony', Pal.indigo),
          brand('Philips', Pal.cyan),
          brand('TCL', Pal.purple),
          brand('Hisense', Pal.green),
          _BrandTile(name: 'Автоподбор', icon: Icons.auto_fix_high_rounded, color: Pal.green, onTap: () => _autoFind('tv')),
          _BrandTile(name: 'Другая', icon: Icons.more_horiz_rounded, color: Pal.muted, onTap: _otherBrand),
          _BrandTile(name: 'Поиск Wi-Fi', icon: Icons.wifi_find_rounded, color: Pal.green, onTap: () => connectFlow(context)),
        ];
      case Cat.phone:
        return [
          _BrandTile(name: 'Найти друга', icon: Icons.person_search_rounded, color: Pal.green, onTap: () => connectFlow(context)),
          _BrandTile(
            name: 'Принимать',
            icon: Icons.phonelink_ring_rounded,
            color: Pal.accent,
            onTap: () => _push(context, const ReceiverScreen()),
          ),
          _BrandTile(name: 'Bluetooth', icon: Icons.bluetooth_rounded, color: Pal.cyan, onTap: _bt),
        ];
    }
  }

  // ---------- приколы ----------

  Future<void> _fart() async {
    final s = fartFx[_rnd.nextInt(fartFx.length)];
    Haptics.medium();
    await _audio.stop();
    await _audio.play(BytesSource(cachedWav(s)));
    Storage.instance.log('💨', s.title);
  }

  Future<void> _withDevice(int tab) async {
    final list = _devices;
    if (list.isEmpty) {
      snack(context, 'Сначала добавьте устройство');
      return;
    }
    if (list.length == 1) {
      await openDevice(context, list.first, tab: tab);
      return;
    }
    await _sheet(context, 'Выберите', [
      for (final d in list)
        Cell(
          leading: deviceBadge(d),
          title: d.name,
          onTap: () {
            Navigator.pop(context);
            openDevice(context, d, tab: tab);
          },
        ),
    ]);
  }

  int _tileN = 0;

  /// Плитка прикола со следующим цветом из палитры.
  Widget _tile({required String emoji, required String label, required VoidCallback onTap}) =>
      FunTile(emoji: emoji, label: label, color: Pal.tiles[_tileN++ % Pal.tiles.length], onTap: onTap);

  List<Widget> _funTiles() {
    _tileN = 0;
    Widget show(String e, String t, int tab) => _tile(emoji: e, label: t, onTap: () => _push(context, ShowScreen(initialTab: tab)));
    final screen = <Widget>[
      show('🖼️', 'Картинки', 1),
      show('✨', 'Анимации', 2),
      show('🔊', 'Звуки', 3),
      _tile(emoji: '📢', label: 'Бегущая строка', onTap: () => openMarquee(context)),
      _tile(emoji: '🎡', label: 'Колесо удачи', onTap: () => openWheel(context)),
      _tile(emoji: '🎲', label: 'Кубик', onTap: () => DiceScreen.open(context)),
      show('📷', 'Своё фото', 4),
      show('⭐', 'Избранное', 0),
    ];
    switch (cat) {
      case Cat.projector:
        return const [];
      case Cat.tv:
        return [
          _tile(emoji: '😈', label: 'С пультом', onTap: () => _withDevice(1)),
          ...screen,
        ];
      case Cat.phone:
        return [
          _tile(emoji: '💨', label: 'Пук', onTap: _fart),
          _tile(emoji: '📲', label: 'Пук другу', onTap: () => _withDevice(0)),
          _tile(
            emoji: '🔦',
            label: TorchDisco.running ? 'Стоп диско' : 'Диско-фонарик',
            onTap: () {
              TorchDisco.toggle();
              setState(() {});
            },
          ),
          show('🔊', 'Звуки', 3),
          _tile(emoji: '📢', label: 'Бегущая строка', onTap: () => openMarquee(context)),
          _tile(emoji: '🎲', label: 'Кубик', onTap: () => DiceScreen.open(context)),
          _tile(emoji: '🎡', label: 'Колесо удачи', onTap: () => openWheel(context)),
        ];
    }
  }

  Widget _grid(List<Widget> tiles) => GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.7,
        children: [for (var i = 0; i < tiles.length; i++) Appear(index: i, child: tiles[i])],
      );

  Widget _cardsCarousel(List<Device> list) {
    if (list.isEmpty) {
      if (cat == Cat.phone) return const SizedBox();
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Appear(child: EmptyStage(projector: cat == Cat.projector)),
      );
    }
    return Column(
      children: [
        SizedBox(
          height: 320,
          child: PageView.builder(
            controller: _cards,
            itemCount: list.length,
            onPageChanged: (i) {
              Haptics.select();
              setState(() => _page = i);
            },
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Appear(
                child: AnimatedBuilder(
                  animation: _cards,
                  builder: (context, _) {
                    var o = 0.0;
                    if (_cards.hasClients && _cards.position.haveDimensions) {
                      o = (_cards.page ?? _page.toDouble()) - i;
                    }
                    return HeroCard(
                      key: ValueKey(list[i].id),
                      device: list[i],
                      offset: o,
                      onOpen: () => openDevice(context, list[i]),
                      onMenu: () => deviceMenu(context, list[i]),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        if (list.length > 1) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < list.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _page ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(color: i == _page ? Pal.text : Pal.faint, borderRadius: BorderRadius.circular(Pal.r(3))),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _nearby() {
    final net = NetScan.instance;
    return ValueListenableBuilder<List<FoundDevice>>(
      valueListenable: net.found,
      builder: (context, found, _) {
        final fresh = found.where((f) => cat.hasFound(f) && !Storage.instance.devices.any((d) => d.ip == f.ip)).toList();
        if (fresh.isEmpty) return const SizedBox();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionTitle('Рядом'),
            Group(children: [
              for (final f in fresh)
                Cell(
                  leading: deviceBadge(Device(id: '', name: f.name, ip: f.ip, type: f.type)),
                  title: f.name,
                  subtitle: f.ip,
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(color: Pal.brand, borderRadius: BorderRadius.circular(Pal.r(20))),
                    child: Text('Добавить', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Pal.on(Pal.brand))),
                  ),
                  onTap: () => _addAndOpen(
                    context,
                    Device(id: DateTime.now().microsecondsSinceEpoch.toString(), name: f.name, ip: f.ip, type: f.type),
                  ),
                ),
            ]),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _devices;
    return Stack(
      children: [
        SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: () => NetScan.instance.scan(force: true),
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(0, 6, 0, 120),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LargeHeader(
                title: cat.title,
                actions: [
                  if (cat == Cat.tv) GlassIconButton(icon: Icons.cast_rounded, onTap: () => showCastSheet(context)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _cardsCarousel(list),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionTitle(list.isEmpty ? 'Марка' : 'Добавить ещё'),
                  _grid(_addTiles()),
                  if (cat != Cat.projector) _nearby(),
                  if (cat == Cat.projector) ...[
                    if (list.isNotEmpty) ...[
                      const SectionTitle('Приколы'),
                      ProjectorTricks(
                        key: ValueKey(list[_page.clamp(0, list.length - 1).toInt()].id),
                        device: list[_page.clamp(0, list.length - 1).toInt()],
                      ),
                    ],
                  ] else ...[
                    const SectionTitle('Приколы'),
                    funGrid(_funTiles()),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
        ),
        Positioned(top: 0, left: 0, right: 0, child: ScrollTitleBar(controller: _scroll, title: cat.title)),
      ],
    );
  }
}

class _BrandTile extends StatelessWidget {
  const _BrandTile({required this.name, required this.color, required this.onTap, this.icon});
  final String name;
  final Color color;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.97,
      child: Container(
        decoration: BoxDecoration(
          color: Pal.surface,
          borderRadius: BorderRadius.circular(Pal.r(18)),
          border: Border.all(color: Pal.line, width: 0.7),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: Pal.text.withAlpha(215), size: 18),
                    const SizedBox(width: 6),
                    Text(name, maxLines: 1, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: Pal.text)),
                  ],
                ),
              )
            else
              FittedBox(
                fit: BoxFit.scaleDown,
                // строгая «каталожная» надпись: тонко, с разрядкой
                child: Text(name.toUpperCase(),
                    maxLines: 1,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Pal.text, letterSpacing: 2.2)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Приколы, которые работают прямо через пульт проектора (ИК или Wi-Fi):
/// стоп-кадр, чёрный экран, качели громкости и т.д. Одно нажатие — и работает.
class ProjectorTricks extends StatefulWidget {
  const ProjectorTricks({super.key, required this.device});
  final Device device;

  @override
  State<ProjectorTricks> createState() => _ProjectorTricksState();
}

class _ProjectorTricksState extends State<ProjectorTricks> {
  /// Самые смешные и надёжные через ИК — показываем первыми.
  static const List<String> _bestTitles = [
    'Вирус',
    'Проектор умирает',
    'Починили… нет',
    'Шпион',
    'Мигалка',
    'Ловушка-стоп-кадр',
    'Проектор тормозит',
    'Ложное выключение',
    'Проектор чихает',
    'Гроза',
    'Проектор засыпает',
    'Старая кассета',
    'Полтергейст',
    'Потеря сигнала',
    'Горки громкости',
    'Громкий урок',
    'Танец формата',
    'Тайный зум',
    'Проектор настраивается',
  ];

  Widget _trickTile(FunTrick t, int i) => FunTile(
        emoji: t.emoji,
        label: t.title,
        color: Pal.tiles[i % Pal.tiles.length],
        onTap: () => _runner.start(t),
        onLongPress: () => snack(context, t.about),
      );

  late final RemoteDriver _driver = DriverPool.acquire(widget.device);
  late final FunRunner _runner = FunRunner(_driver)
    ..onStart = (t) => Storage.instance.log(t.emoji, '${t.title} · ${widget.device.name}');

  @override
  void initState() {
    super.initState();
    // ИК-пульту нужно загрузить коды, чтобы знать, какие приколы доступны.
    _driver.ensureConnected().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _runner.dispose();
    DriverPool.release(widget.device);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tricks = funTricks.where((t) => t.available(_runner)).toList();
    final best = <FunTrick>[
      for (final name in _bestTitles)
        for (final t in tricks)
          if (t.title == name) t,
    ];
    final rest = [for (final t in tricks) if (!best.contains(t)) t];
    if (best.isEmpty) best.addAll(rest.take(9));
    rest.removeWhere(best.contains);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueListenableBuilder<String?>(
          valueListenable: _runner.running,
          builder: (context, running, _) {
            if (running == null) return const SizedBox();
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                decoration: BoxDecoration(color: Pal.surface3, borderRadius: BorderRadius.circular(Pal.r(20))),
                child: Row(
                  children: [
                    const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(running, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body)),
                    Pressable(
                      onTap: _runner.stop,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(color: Pal.red, borderRadius: BorderRadius.circular(Pal.r(16))),
                        child: const Text('Стоп', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        if (_driver is IrDriver && (_driver as IrDriver).needsSetup)
          IrSetupCard(driver: _driver as IrDriver, onDone: () => setState(() {})),
        if (tricks.isEmpty)
          Glass(child: Text('Загружаю…', style: T.sub))
        else ...[
          RouletteBanner(onTap: () => showPrankRoulette(context, tricks: tricks, onRun: _runner.start)),
          const SizedBox(height: 12),
          funGrid([for (var i = 0; i < best.length; i++) _trickTile(best[i], i)]),
          if (rest.isNotEmpty)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text('Ещё приколы (${rest.length})', style: T.headline),
                children: [funGrid([for (var i = 0; i < rest.length; i++) _trickTile(rest[i], i + best.length)])],
              ),
            ),
        ],
      ],
    );
  }
}
