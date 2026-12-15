import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/responsive/adaptive_modal.dart';
import '../portadas_seda.dart';
import '../tema_seda.dart';
import 'perfil_capas_seda.dart';
import 'perfil_claro_seda.dart';
import 'perfil_esencial_seda.dart';
import 'perfil_retrato_seda.dart';

// Los tres Perfil de la D, para compararlos:
//  - «De siempre» (`PortadaPerfilSeda`): el que ya había, intacto;
//  - «Retrato» (`PerfilRetratoSeda`): la persona arriba, con el aro ondulado del nivel, y todo en una
//    sola lista;
//  - «Capas» (`PerfilCapasSeda`): una cabecera coral que se pliega al bajar y dos pestañas, Tú y
//    Ajustes (con buscador);
//  - «Claro» (`PerfilClaroSeda`): casi sin coral, tarjetas blancas sobre el papel, cada ajuste en
//    su color (los círculos tonales de Material 3) y listas segmentadas;
//  - «Esencial» (`PerfilEsencialSeda`): lo mínimo y cada cosa una vez (sin las cifras, que están en
//    el Panel), con la estética del Claro.
// Se elige en el propio Perfil (Diseño → «Estilo del perfil») o con la pulsación larga en su botón de
// la isla, que funciona con los tres. Se guarda en el disco. Solo existe en la D. Mismo patrón que
// `estilo_panel_seda.dart`.

enum EstiloPerfil { deSiempre, retrato, capas, claro, esencial }

extension EstiloPerfilX on EstiloPerfil {
  String get nombre => switch (this) {
        EstiloPerfil.deSiempre => 'De siempre',
        EstiloPerfil.retrato => 'Retrato',
        EstiloPerfil.capas => 'Capas',
        EstiloPerfil.claro => 'Claro',
        EstiloPerfil.esencial => 'Esencial',
      };

  String get lema => switch (this) {
        EstiloPerfil.deSiempre => 'Centrado, en filas',
        EstiloPerfil.retrato => 'Tú arriba, una lista',
        EstiloPerfil.capas => 'Pestañas y buscador',
        EstiloPerfil.claro => 'Blanco y en color',
        EstiloPerfil.esencial => 'Solo lo necesario',
      };

  String get guardado => switch (this) {
        EstiloPerfil.deSiempre => 'siempre',
        EstiloPerfil.retrato => 'retrato',
        EstiloPerfil.capas => 'capas',
        EstiloPerfil.claro => 'claro',
        EstiloPerfil.esencial => 'esencial',
      };
}

/// Cuál de los tres Perfil se ve. Lo crea el armazón de la D y lo leen el Perfil y el atajo de la isla.
class EstiloPerfilSeda extends ChangeNotifier {
  static const String clave = 'seda.perfil.estilo';

  /// Si no se ha elegido nunca: el Esencial (el último), para verlo nada más abrir.
  static const EstiloPerfil porDefecto = EstiloPerfil.esencial;

  /// Lo último leído o elegido en esta ejecución (al volver a montar el armazón no hay que esperar
  /// al disco).
  static EstiloPerfil? _ultimo;

  EstiloPerfilSeda() : _estilo = _ultimo ?? porDefecto, _listo = _ultimo != null;

  EstiloPerfil _estilo;
  EstiloPerfil get estilo => _estilo;

  /// Ya se sabe cuál toca. Antes, el Perfil no se pinta (no se monta uno para cambiarlo enseguida).
  bool _listo;
  bool get listo => _listo;

  bool _vivo = true;

  static EstiloPerfil _leer(String? s) =>
      EstiloPerfil.values.firstWhere((e) => e.guardado == s, orElse: () => porDefecto);

  Future<void> cargar() async {
    if (_listo) return;
    try {
      final p = await SharedPreferences.getInstance();
      _estilo = _leer(p.getString(clave));
    } catch (_) {
      // Sin disco, el de por defecto.
    }
    _ultimo = _estilo;
    _listo = true;
    if (_vivo) notifyListeners();
  }

  Future<void> poner(EstiloPerfil e) async {
    _listo = true;
    if (e == _estilo) return;
    _estilo = e;
    _ultimo = e;
    if (_vivo) notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(clave, e.guardado);
    } catch (_) {
      // Sin disco, vale para esta sesión.
    }
  }

  @override
  void dispose() {
    _vivo = false;
    super.dispose();
  }

  /// Solo para los tests: olvida lo leído en esta ejecución.
  @visibleForTesting
  static void olvidar() => _ultimo = null;
}

/// El Perfil de la D según lo elegido. Sin [EstiloPerfilSeda] encima, el de siempre. Al cambiar de
/// estilo, el nuevo entra fundiéndose (y, como se construye a la vista, con sus bloques escalonados).
class PerfilSeda extends StatelessWidget {
  const PerfilSeda({super.key});

  @override
  Widget build(BuildContext context) {
    final estilo = context.watch<EstiloPerfilSeda?>();
    if (estilo == null) return const PortadaPerfilSeda();
    if (!estilo.listo) return const ColoredBox(color: kFondoSeda, child: SizedBox.expand());
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      reverseDuration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (hijo, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween<double>(begin: 0.985, end: 1).animate(a), child: hijo),
      ),
      child: KeyedSubtree(
        key: ValueKey(estilo.estilo),
        child: switch (estilo.estilo) {
          EstiloPerfil.deSiempre => const PortadaPerfilSeda(),
          EstiloPerfil.retrato => const PerfilRetratoSeda(),
          EstiloPerfil.capas => const PerfilCapasSeda(),
          EstiloPerfil.claro => const PerfilClaroSeda(),
          EstiloPerfil.esencial => const PerfilEsencialSeda(),
        },
      ),
    );
  }
}

/// La hoja para elegir el estilo del Perfil: tres miniaturas. Al elegir, la hoja se cierra y el
/// Perfil cambia debajo (así se ve la entrada del nuevo).
void abrirSelectorPerfil(BuildContext context, [EstiloPerfilSeda? estilo]) {
  estilo ??= context.read<EstiloPerfilSeda?>();
  if (estilo == null) return;
  final elegido = estilo;
  showAdaptiveModal<void>(
    context: context,
    useRootNavigator: true,
    dialogMaxWidth: 520,
    backgroundColor: kFondoSeda,
    builder: (_) => ChangeNotifierProvider<EstiloPerfilSeda>.value(value: elegido, child: const _HojaEstilo()),
  );
}

class _HojaEstilo extends StatefulWidget {
  const _HojaEstilo();

  @override
  State<_HojaEstilo> createState() => _HojaEstiloState();
}

class _HojaEstiloState extends State<_HojaEstilo> {
  EstiloPerfil? _marcado;
  bool _cerrando = false;

  void _elegir(EstiloPerfil e) {
    if (_cerrando) return;
    final estilo = context.read<EstiloPerfilSeda>();
    HapticFeedback.selectionClick();
    setState(() => _marcado = e);
    if (e == estilo.estilo) return;
    _cerrando = true;
    // Se ve la marca posarse; luego se cierra y, ya sin la hoja delante, cambia el Perfil.
    final navegador = Navigator.of(context);
    Future<void>.delayed(const Duration(milliseconds: 260), () {
      if (!mounted) return;
      navegador.pop();
      Future<void>.delayed(const Duration(milliseconds: 140), () => estilo.poner(e));
    });
  }

  @override
  Widget build(BuildContext context) {
    final actual = _marcado ?? context.watch<EstiloPerfilSeda>().estilo;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(width: 36, height: 4, decoration: BoxDecoration(color: kLineaSeda, borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 18),
            const Text('Estilo del perfil',
                style: TextStyle(color: kTintaSeda, fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: -0.5)),
            const SizedBox(height: 4),
            const Text('Cómo se ve esta pantalla. Lo puedes cambiar cuando quieras.',
                style: TextStyle(color: kGrisSeda, fontSize: 13.5, height: 1.35)),
            const SizedBox(height: 20),
            // Tres por fila (con cinco, la segunda va centrada): en una sola fila no cabrían.
            LayoutBuilder(builder: (context, c) {
              const hueco = 12.0;
              final ancho = (c.maxWidth - hueco * 2) / 3;
              return Wrap(
                alignment: WrapAlignment.center,
                spacing: hueco,
                runSpacing: 18,
                children: [
                  for (final e in EstiloPerfil.values)
                    SizedBox(
                      width: ancho,
                      child: _Opcion(
                        key: ValueKey('perfil.estilo.${e.guardado}'),
                        estilo: e,
                        marcado: e == actual,
                        onTap: () => _elegir(e),
                      ),
                    ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _Opcion extends StatelessWidget {
  const _Opcion({super.key, required this.estilo, required this.marcado, required this.onTap});

  final EstiloPerfil estilo;
  final bool marcado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pulsable(
      onTap: onTap,
      haptica: false,
      child: Column(children: [
        AspectRatio(
          aspectRatio: 0.66,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: kCurvaSeda,
            decoration: BoxDecoration(
              color: kSuperficieSeda,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: marcado ? kAcentoOscuroSeda : kLineaSeda, width: marcado ? 2 : 1),
              boxShadow: marcado
                  ? [BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.22), blurRadius: 18, offset: const Offset(0, 6))]
                  : sombraSeda(0.5),
            ),
            child: Stack(children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: CustomPaint(painter: _Miniatura(estilo)),
                ),
              ),
              Positioned(
                top: 6,
                right: 6,
                child: AnimatedScale(
                  scale: marcado ? 1 : 0,
                  duration: const Duration(milliseconds: 360),
                  curve: marcado ? Curves.elasticOut : Curves.easeIn,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(gradient: kDegradadoCoral, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded, size: 14, color: Colors.white),
                  ),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        // Cuatro en fila: en un móvil estrecho el nombre se encoge, nunca se corta.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(estilo.nombre,
              maxLines: 1,
              style: TextStyle(
                color: marcado ? kAcentoProfundoSeda : kTintaSeda,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              )),
        ),
        const SizedBox(height: 2),
        Text(estilo.lema,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: const TextStyle(color: kGrisSeda, fontSize: 11.5, height: 1.3)),
      ]),
    );
  }
}

/// Un esquema de cada Perfil, a trazo de líneas: lo justo para reconocerlo.
class _Miniatura extends CustomPainter {
  const _Miniatura(this.estilo);

  final EstiloPerfil estilo;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final linea = Paint()..color = const Color(0xFFEDE5E1);
    final suave = Paint()..color = kAcentoSuaveSeda;
    final coral = Paint()..color = kAcentoSeda;
    final tinta = Paint()..color = const Color(0xFFD9D2CE);
    canvas.drawRect(Offset.zero & size, Paint()..color = kFondoSeda);

    RRect r(double x, double y, double ww, double hh, [double rad = 4]) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, ww, hh), Radius.circular(rad));

    void filas(double y, int n, {double alto = 9}) {
      canvas.drawRRect(r(w * 0.1, y, w * 0.8, n * (alto + 4) + 4, 6), Paint()..color = Colors.white);
      for (var i = 0; i < n; i++) {
        final yy = y + 4 + i * (alto + 4);
        canvas.drawCircle(Offset(w * 0.1 + 8, yy + alto / 2), 3, estilo == EstiloPerfil.retrato ? suave : tinta);
        canvas.drawRRect(r(w * 0.1 + 15, yy + alto / 2 - 1.5, w * 0.4, 3, 2), linea);
      }
    }

    switch (estilo) {
      case EstiloPerfil.deSiempre:
        canvas.drawCircle(Offset(w / 2, h * 0.14), w * 0.13, coral);
        canvas.drawRRect(r(w * 0.3, h * 0.25, w * 0.4, 4, 2), tinta);
        for (var i = 0; i < 3; i++) {
          canvas.drawRRect(r(w * (0.18 + i * 0.24), h * 0.31, w * 0.16, 5, 2), suave);
        }
        filas(h * 0.4, 3);
        filas(h * 0.68, 3);
      case EstiloPerfil.retrato:
        final c = Offset(w * 0.24, h * 0.13);
        canvas.drawCircle(c, w * 0.15, Paint()
          ..color = kAcentoSeda
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
        canvas.drawCircle(c, w * 0.11, suave);
        canvas.drawRRect(r(w * 0.46, h * 0.09, w * 0.4, 5, 2), tinta);
        canvas.drawRRect(r(w * 0.46, h * 0.15, w * 0.26, 4, 2), linea);
        canvas.drawRRect(r(w * 0.1, h * 0.26, w * 0.38, 9, 5), suave);
        canvas.drawRRect(r(w * 0.52, h * 0.26, w * 0.38, 9, 5), Paint()..color = Colors.white);
        canvas.drawRRect(r(w * 0.1, h * 0.35, w * 0.8, h * 0.14, 6), Paint()..color = Colors.white);
        for (var i = 0; i < 12; i++) {
          final alto = 3.0 + (i * 7 % 5) * 1.6;
          canvas.drawRRect(r(w * 0.15 + i * w * 0.058, h * 0.46 - alto, w * 0.035, alto, 1.5), coral);
        }
        filas(h * 0.54, 2);
        filas(h * 0.74, 3);
      case EstiloPerfil.capas:
        final fondo = Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF2BFB2), kFondoSeda],
          ).createShader(Rect.fromLTWH(0, 0, w, h * 0.34));
        canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.34), fondo);
        canvas.drawCircle(Offset(w / 2, h * 0.13), w * 0.13, Paint()..color = Colors.white);
        canvas.drawRRect(r(w * 0.3, h * 0.24, w * 0.4, 4, 2), tinta);
        canvas.drawRRect(r(w * 0.12, h * 0.33, w * 0.76, 10, 5), Paint()..color = Colors.white);
        canvas.drawRRect(r(w * 0.12, h * 0.33, w * 0.38, 10, 5), coral);
        canvas.drawRRect(r(w * 0.1, h * 0.43, w * 0.8, h * 0.13, 6), Paint()..color = Colors.white);
        canvas.drawCircle(Offset(w * 0.24, h * 0.495), w * 0.07, Paint()
          ..color = kAcentoSeda
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6);
        for (var i = 0; i < 5; i++) {
          for (var j = 0; j < 3; j++) {
            canvas.drawRRect(
              r(w * (0.42 + i * 0.09), h * (0.455 + j * 0.03), w * 0.06, w * 0.06, 1.5),
              Paint()..color = Color.lerp(kAcentoSuaveSeda, kAcentoSeda, ((i + j * 2) % 4) / 3)!,
            );
          }
        }
        filas(h * 0.62, 2);
        canvas.drawRRect(r(w * 0.1, h * 0.8, w * 0.8, h * 0.13, 6), Paint()..color = Colors.white);
        canvas.drawRRect(r(w * 0.16, h * 0.85, w * 0.5, 3, 2), linea);
      case EstiloPerfil.esencial:
        final blanco = Paint()..color = Colors.white;
        canvas.drawCircle(Offset(w / 2, h * 0.14), w * 0.13, suave);
        canvas.drawCircle(Offset(w / 2 + w * 0.1, h * 0.14 + w * 0.1), w * 0.045, blanco);
        canvas.drawRRect(r(w * 0.28, h * 0.26, w * 0.44, 4.5, 2), tinta);
        canvas.drawRRect(r(w * 0.34, h * 0.31, w * 0.32, 7, 4), Paint()..color = const Color(0xFFDCE9EC));
        const tonos = [
          Color(0xFF2F5BD3), Color(0xFF6B42C2), Color(0xFF4347B8),
          Color(0xFFC0520E), Color(0xFF1C8448), Color(0xFFB4294F),
        ];
        for (var i = 0; i < 6; i++) {
          final y = h * 0.42 + i * (h * 0.072) + (i >= 3 ? 7 : 0);
          final primera = i % 3 == 0;
          final ultima = i % 3 == 2;
          canvas.drawRRect(
            RRect.fromRectAndCorners(
              Rect.fromLTWH(w * 0.1, y, w * 0.8, h * 0.064),
              topLeft: Radius.circular(primera ? 6 : 2),
              topRight: Radius.circular(primera ? 6 : 2),
              bottomLeft: Radius.circular(ultima ? 6 : 2),
              bottomRight: Radius.circular(ultima ? 6 : 2),
            ),
            blanco,
          );
          canvas.drawCircle(Offset(w * 0.1 + 8, y + h * 0.032), 3.2, Paint()..color = tonos[i].withValues(alpha: 0.8));
          canvas.drawRRect(r(w * 0.1 + 16, y + h * 0.032 - 1.5, w * 0.34, 3, 2), tinta);
        }
      case EstiloPerfil.claro:
        canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
        final gris = Paint()..color = const Color(0xFFF1F2F4);
        canvas.drawCircle(Offset(w / 2, h * 0.13), w * 0.15, Paint()
          ..color = const Color(0xFF5E9AA8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6);
        canvas.drawCircle(Offset(w / 2, h * 0.13), w * 0.11, gris);
        canvas.drawRRect(r(w * 0.3, h * 0.24, w * 0.4, 4, 2), tinta);
        canvas.drawRRect(r(w * 0.1, h * 0.29, w * 0.38, 8, 4), Paint()..color = const Color(0xFF1B1C1F));
        canvas.drawRRect(r(w * 0.52, h * 0.29, w * 0.38, 8, 4), Paint()
          ..color = const Color(0xFFE3E5E9)
          ..style = PaintingStyle.stroke);
        const colores = [Color(0xFFC0520E), Color(0xFFA86500), Color(0xFF2F5BD3)];
        for (var i = 0; i < 3; i++) {
          final x = w * (0.1 + i * 0.28);
          canvas.drawRRect(r(x, h * 0.37, w * 0.24, h * 0.1, 5), gris);
          canvas.drawCircle(Offset(x + 6, h * 0.37 + 6), 3, Paint()..color = colores[i].withValues(alpha: 0.75));
        }
        const filasColor = [
          Color(0xFF6B42C2), Color(0xFF2F5BD3), Color(0xFF0F7A72),
          Color(0xFFB4294F), Color(0xFFC0520E), Color(0xFF1C8448),
        ];
        for (var i = 0; i < 6; i++) {
          final y = h * 0.52 + i * (h * 0.068) + (i >= 3 ? 6 : 0);
          canvas.drawRRect(r(w * 0.1, y, w * 0.8, h * 0.06, (i % 3 == 0 || i % 3 == 2) ? 5 : 2), gris);
          canvas.drawCircle(Offset(w * 0.1 + 8, y + h * 0.03), 3.2, Paint()..color = filasColor[i].withValues(alpha: 0.8));
          canvas.drawRRect(r(w * 0.1 + 16, y + h * 0.03 - 1.5, w * 0.38, 3, 2), tinta);
        }
    }
    // Un hilo de la isla abajo, para leerlo como pantalla.
    canvas.drawRRect(r(w * 0.28, h - 9, w * 0.44, 5, 3), Paint()..color = const Color(0xFFE5DCD8));
  }

  @override
  bool shouldRepaint(covariant _Miniatura old) => old.estilo != estilo;
}
