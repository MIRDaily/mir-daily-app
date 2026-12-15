import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/sticker/sticker.dart';
import '../versus/models/versus_models.dart';
import '../versus/widgets/versus_salida.dart';

/// PRUEBA: la salida del Versus clásico a pantalla completa, en bucle y con
/// jugadores de mentira, para verla sin montar una sala con otra persona.
class SalidaVersusDemo extends StatefulWidget {
  const SalidaVersusDemo({super.key});

  @override
  State<SalidaVersusDemo> createState() => _SalidaVersusDemoState();
}

class _SalidaVersusDemoState extends State<SalidaVersusDemo> {
  static const _nombres = ['Tú', 'Pablo R.', 'Marta', 'Dr. Ibáñez', 'Lucía', 'Nacho', 'Carmen', 'Íñigo'];

  int _jugadores = 2;
  int _vuelta = 0;
  Timer? _bucle;

  @override
  void initState() {
    super.initState();
    // Se repite sola: 3 s de salida y un respiro antes de la siguiente.
    _bucle = Timer.periodic(const Duration(milliseconds: 4200), (_) {
      if (mounted) setState(() => _vuelta++);
    });
  }

  @override
  void dispose() {
    _bucle?.cancel();
    super.dispose();
  }

  List<VersusPlayer> get _sala => [
        for (var i = 0; i < _jugadores; i++)
          VersusPlayer(
            id: 'demo-$i',
            nickname: _nombres[i],
            avatarId: i + 1,
            score: 0,
            isGuest: false,
            left: false,
          ),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('Salida del clásico', style: TextStyle(color: kInk, fontWeight: FontWeight.w900)),
        actions: [
          for (final n in [2, 4, 8])
            TextButton(
              onPressed: () => setState(() {
                _jugadores = n;
                _vuelta++;
              }),
              child: Text(
                '$n',
                style: TextStyle(
                  color: _jugadores == n ? AppColors.primaryDark : kMuted,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: VersusSalida(
          key: ValueKey('$_jugadores-$_vuelta'),
          players: _sala,
          meId: 'demo-0',
          total: 10,
          restanteMs: 3000,
        ),
      ),
    );
  }
}
