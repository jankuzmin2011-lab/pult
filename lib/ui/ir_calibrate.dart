// Настройка ИК-пульта проектора за 10 секунд: находим «свой» набор кодов.
// После этого кнопки и приколы работают быстрее и без двойных нажатий.
import 'package:flutter/material.dart';

import '../drivers/driver.dart';
import '../drivers/ir_driver.dart';
import 'kit.dart';

class IrCalibrateScreen extends StatefulWidget {
  const IrCalibrateScreen({super.key, required this.driver});
  final IrDriver driver;

  @override
  State<IrCalibrateScreen> createState() => _IrCalibrateScreenState();
}

class _IrCalibrateScreenState extends State<IrCalibrateScreen> {
  int _i = 0;
  bool _sent = false;
  bool _busy = false;

  int get _n => widget.driver.variantCount;

  Future<void> _test() async {
    if (_busy) return;
    setState(() => _busy = true);
    Haptics.medium();
    await widget.driver.testVariant(_i);
    if (mounted) {
      setState(() {
        _busy = false;
        _sent = true;
      });
    }
  }

  Future<void> _no() async {
    if (_i + 1 >= _n) {
      await widget.driver.lock(null);
      if (!mounted) return;
      snack(context, 'Не нашли — пульт будет слать все коды');
      Navigator.pop(context, false);
      return;
    }
    setState(() {
      _i++;
      _sent = false;
    });
    await _test();
  }

  Future<void> _yes() async {
    await widget.driver.lock(_i);
    try {
      await widget.driver.send(RKey.back); // закрыть меню
    } catch (_) {}
    Haptics.success();
    if (!mounted) return;
    Confetti.burst(context);
    snack(context, 'Готово! Пульт настроен');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Настройка пульта', style: T.headline), centerTitle: true),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            children: [
              const Spacer(),
              ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: Image.asset('assets/mascot.png', width: 132, height: 132),
              ),
              const SizedBox(height: 22),
              Text(_sent ? 'На проекторе что-то появилось?' : 'Наведите телефон на проектор',
                  textAlign: TextAlign.center, style: T.title),
              const SizedBox(height: 8),
              Text('Вариант ${_i + 1} из $_n', style: T.sub),
              const Spacer(),
              if (!_sent)
                WideBtn(
                  text: _busy ? 'Отправляю…' : 'Проверить',
                  icon: Icons.settings_remote_rounded,
                  color: Pal.brand,
                  onTap: _test,
                )
              else ...[
                pair(
                  WideBtn(text: 'Нет', icon: Icons.close_rounded, onTap: _no),
                  WideBtn(text: 'Да!', icon: Icons.check_rounded, color: Pal.green, onTap: _yes),
                ),
                const SizedBox(height: 6),
                TextButton(onPressed: _test, child: const Text('Отправить ещё раз')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Карточка «Настроить пульт» — показывается, пока свой набор кодов не найден.
class IrSetupCard extends StatelessWidget {
  const IrSetupCard({super.key, required this.driver, required this.onDone});
  final IrDriver driver;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Pressable(
        scale: 0.98,
        onTap: () async {
          await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => IrCalibrateScreen(driver: driver)));
          onDone();
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
          decoration: BoxDecoration(color: Pal.brand, borderRadius: BorderRadius.circular(20)),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset('assets/mascot.png', width: 40, height: 40),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text('Настроить пульт · 10 секунд',
                    style: TextStyle(color: Pal.on(Pal.brand), fontWeight: FontWeight.w700, fontSize: 15.5)),
              ),
              Icon(Icons.chevron_right_rounded, color: Pal.on(Pal.brand)),
            ],
          ),
        ),
      ),
    );
  }
}
