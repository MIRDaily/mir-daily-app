import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/models/progress.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/progress_provider.dart';
import '../../../core/theme/levels.dart';
import '../../../features/profile/widgets/progress_section.dart';
import '../../comun/ajustes.dart';
import '../../comun/escaparate_premium.dart';
import '../../comun/variante.dart';
import '../tema_seda.dart';
import '../../../features/musica/musica_screen.dart';
import '../../../features/profile/screens/avisos_screen.dart';
import '../../../features/profile/screens/creditos_screen.dart';
import 'carne_3d_seda.dart';
import 'piezas_perfil_seda.dart';
import 'ruta_suave_seda.dart';

// Perfil de la D · Esencial.
//
// Lo mínimo, y cada cosa una sola vez:
//  - quién eres: la foto (tocarla la cambia), el nombre, el usuario y el nivel con su rango, que abre
//    tu progreso. Nada de cifras ni actividad: racha, récord, dailys, XP y los últimos 30 días ya
//    están en el Panel;
//  - los ajustes en una lista, sin dos caminos a lo mismo («Cambiar avatar» es tocar la foto; editar
//    los datos es una fila, no también un botón);
//  - debajo de cada fila, solo un valor cuando lo hay (la versión, el disco, el gesto del sobre):
//    ni descripciones ni «Activado» bajo un interruptor que ya lo dice.
// La estética es la del Claro: el papel de siempre, filas blancas en listas segmentadas, cada icono
// con su color y la onda de Material al tocar.

const Color _blanco = Colors.white;
const Color _tinta = Color(0xFF1B1C1F);
const Color _gris = Color(0xFF5E636B);
const Color _grisClaro = Color(0xFFA2A7AE);

/// Un color tonal de Material 3: el fondo claro del círculo y el icono, saturado.
class _Tono {
  const _Tono(this.fondo, this.icono);

  final Color fondo;
  final Color icono;
}

const _azul = _Tono(Color(0xFFDCE6FF), Color(0xFF2F5BD3));
const _verde = _Tono(Color(0xFFD3F0DD), Color(0xFF1C8448));
const _ambar = _Tono(Color(0xFFFFE8BF), Color(0xFFA86500));
const _violeta = _Tono(Color(0xFFE9DDFF), Color(0xFF6B42C2));
const _rosa = _Tono(Color(0xFFFFD9E3), Color(0xFFB4294F));
const _turquesa = _Tono(Color(0xFFCDEFEC), Color(0xFF0F7A72));
const _naranja = _Tono(Color(0xFFFFDCC9), Color(0xFFC0520E));
const _indigo = _Tono(Color(0xFFDFE1FF), Color(0xFF4347B8));
const _pizarra = _Tono(Color(0xFFE4E7EB), Color(0xFF4A5059));
const _rojo = _Tono(Color(0xFFFFE4E0), Color(0xFFBA1A1A));

/// Una fila: qué es, su icono y color, el valor (si lo hay) y qué hace.
class _Entrada {
  const _Entrada({
    required this.id,
    required this.titulo,
    required this.icono,
    required this.tono,
    required this.alTocar,
    this.valor,
    this.interruptor,
    this.alCambiar,
    this.globo = 0,
    this.clave,
  });

  final String id;
  final String titulo;
  final IconData icono;
  final _Tono tono;
  final String? valor;
  final bool? interruptor;
  final ValueChanged<bool>? alCambiar;
  final int globo;
  final void Function(BuildContext fila) alTocar;

  /// La llave de la fila (por defecto, `ajuste.<id>`).
  final String? clave;
}

class PerfilEsencialSeda extends StatelessWidget {
  const PerfilEsencialSeda({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider<PerfilVivo>(
        create: (ctx) => PerfilVivo(ctx)..cargarTrasElFotograma(),
        child: const _Esencial(),
      );
}

class _Esencial extends StatefulWidget {
  const _Esencial();

  @override
  State<_Esencial> createState() => _EsencialState();
}

class _EsencialState extends State<_Esencial> {
  final ValueNotifier<double> _compacta = ValueNotifier(0);

  @override
  void dispose() {
    _compacta.dispose();
    super.dispose();
  }

  bool _alScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final v = ((n.metrics.pixels - 150) / 40).clamp(0.0, 1.0);
    if ((v - _compacta.value).abs() > 0.01 || v == 0 || v == 1) _compacta.value = v;
    return false;
  }

  /// Los grupos de esta variante, con cada acción una sola vez. Las acciones son las de siempre
  /// (`gruposPerfilSeda`, que tira de `comun/ajustes.dart`); aquí solo se ordenan y se aligeran.
  List<(String, List<_Entrada>)> _grupos(BuildContext context, PerfilVivo vivo) {
    final todos = {for (final g in gruposPerfilSeda(context)) for (final a in g.ajustes) a.id: a};

    _Entrada? de(
      String id,
      _Tono tono, {
      String? titulo,
      String? valor,
      IconData? icono,
      void Function(BuildContext fila)? alTocar,
    }) {
      final a = todos[id];
      if (a == null) return null;
      return _Entrada(
        id: id,
        titulo: titulo ?? a.titulo,
        icono: icono ?? a.icono,
        tono: tono,
        valor: valor,
        interruptor: a.interruptor,
        alCambiar: a.alCambiar,
        globo: a.globo,
        alTocar: alTocar ?? a.alTocar,
      );
    }

    final musica = todos['musica'];
    // El disco que suena (si la música está puesta); que está puesta ya lo dice el interruptor.
    final disco = (musica?.interruptor ?? false) ? musica?.detalle : null;
    final musicaValor = disco == 'Activada' ? null : disco;
    final variante = Provider.of<VarianteActual?>(context, listen: false)?.valor.nombre;

    return [
      (
        'Cuenta',
        [
          de('datos', _azul, titulo: 'Editar perfil'),
          _Entrada(
            id: 'carne',
            clave: 'd.carne',
            titulo: 'Carné',
            icono: Icons.badge_outlined,
            tono: _violeta,
            // El carné flotante: no existe hasta que se toca.
            alTocar: (_) => abrirCarne3D(context, vivo),
          ),
          // Lo que abre una pantalla entra con la transición sencilla, no con la de Studio.
          de('inbox', _indigo, alTocar: (_) => abrirSuave(context, const AvisosScreen())),
          de('creditos', _ambar, alTocar: (_) => abrirSuave(context, const CreditosScreen())),
          _Entrada(
            id: 'premium',
            titulo: 'Hazte PRO',
            icono: Icons.workspace_premium_outlined,
            tono: _naranja,
            valor: 'Próximamente',
            alTocar: (_) => abrirSuave(context, const EscaparatePremium()),
          ),
        ].nonNulls.toList(),
      ),
      (
        'Preferencias',
        [
          de('notificaciones', _naranja),
          de('tutoriales', _verde),
          de('sobre', _violeta, valor: todos['sobre']?.detalle),
          de('musica', _rosa, valor: musicaValor, alTocar: (_) => abrirSuave(context, const MusicaScreen())),
          de('musica_carga', _turquesa),
        ].nonNulls.toList(),
      ),
      (
        'Diseño',
        [
          de('navegacion', _indigo, valor: variante),
          de('estilo_perfil', _rosa, valor: todos['estilo_perfil']?.detalle),
          de('estilo_studio', _naranja),
          de('estilo_cabecera', _violeta),
          de('estilo_panel', _turquesa),
          de('estilo_daily', _azul),
          de('estilo_versus', _ambar),
        ].nonNulls.toList(),
      ),
      (
        'Ayuda',
        [
          de('ayuda', _pizarra),
          de('privacidad', _verde),
          de('rehacer', _turquesa, titulo: 'Volver a ver la bienvenida', icono: Icons.waving_hand_outlined),
          de('novedades', _azul, valor: todos['novedades']?.detalle),
        ].nonNulls.toList(),
      ),
      (
        'Pruebas',
        [de('simular', _ambar)].nonNulls.toList(),
      ),
    ].where((g) => g.$2.isNotEmpty).toList();
  }

  @override
  Widget build(BuildContext context) {
    final vivo = context.watch<PerfilVivo>();
    final progreso = context.watch<ProgressProvider?>()?.progress;
    final grupos = _grupos(context, vivo);
    final pad = MediaQuery.paddingOf(context);
    final ancho = MediaQuery.sizeOf(context).width;
    final lateral = ancho > kAnchoPaginaSeda + 40 ? (ancho - kAnchoPaginaSeda) / 2 : 18.0;
    final tema = Theme.of(context).copyWith(
      splashFactory: InkRipple.splashFactory,
      highlightColor: const Color(0x0A000000),
      splashColor: const Color(0x14000000),
    );

    var orden = 0;
    Widget entra(Widget hijo) => AparicionSeda(orden: orden++, child: hijo);

    final lista = ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      scrollCacheExtent: const ScrollCacheExtent.pixels(4000),
      padding: EdgeInsets.fromLTRB(lateral, pad.top + 28, lateral, 150),
      children: [
        entra(_Cabecera(progreso: progreso, vivo: vivo)),
        for (final (i, (titulo, filas)) in grupos.indexed)
          entra(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _Rotulo(titulo, arriba: i == 0 ? 30 : 26),
            _Segmentos(filas: filas),
          ])),
        const SizedBox(height: 26),
        const _Salir(),
        const PieSeda(),
      ],
    );

    return Theme(
      data: tema,
      child: ColoredBox(
        color: kFondoSeda,
        child: Stack(children: [
          NotificationListener<ScrollNotification>(
            onNotification: _alScroll,
            child: RefreshIndicator(
              color: _tinta,
              backgroundColor: _blanco,
              displacement: pad.top + 40,
              onRefresh: vivo.cargar,
              child: lista,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: ValueListenableBuilder<double>(
              valueListenable: _compacta,
              builder: (context, v, _) {
                if (v <= 0) return const SizedBox.shrink();
                return IgnorePointer(
                  child: Opacity(
                    opacity: v,
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                        child: Container(
                          padding: EdgeInsets.only(top: pad.top + 12, bottom: 12),
                          decoration: BoxDecoration(
                            color: kFondoSeda.withValues(alpha: 0.86),
                            border: Border(bottom: BorderSide(color: Colors.black.withValues(alpha: 0.06 * v))),
                          ),
                          alignment: Alignment.center,
                          child: Transform.translate(
                            offset: Offset(0, 6 * (1 - v)),
                            child: const Text('Perfil', style: TextStyle(color: _tinta, fontSize: 16, fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

// =============================================================================
// Quién eres
// =============================================================================

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.progreso, required this.vivo});

  final UserProgress? progreso;
  final PerfilVivo vivo;

  @override
  Widget build(BuildContext context) {
    final perfil = context.watch<AuthProvider>().profile;
    final usuario = perfil?.username;
    final p = progreso;
    final rango = p == null ? null : rankForLevel(p.level);
    return Column(children: [
      // La foto: tocarla la cambia (el lápiz lo dice). Es el único camino, no hay fila aparte.
      Pulsable(
        key: const ValueKey('ajuste.avatar'),
        onTap: () => abrirSelectorAvatar(context),
        child: SizedBox(
          width: 96,
          height: 96,
          child: Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(shape: BoxShape.circle, color: kAcentoSuaveSeda, boxShadow: sombraSeda(0.8)),
              child: ClipOval(child: imagenAvatar(perfil?.avatarId ?? 1)),
            ),
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _blanco,
                  shape: BoxShape.circle,
                  border: Border.all(color: kFondoSeda, width: 2.5),
                  boxShadow: sombraSeda(0.6),
                ),
                child: const Icon(Icons.edit_outlined, size: 15, color: _tinta),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 16),
      Text(
        perfil?.fullName ?? 'Tu perfil',
        textAlign: TextAlign.center,
        maxLines: 2,
        style: const TextStyle(color: _tinta, fontSize: 26, fontWeight: FontWeight.w600, letterSpacing: -0.7, height: 1.15),
      ),
      if (usuario != null && usuario.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text('@$usuario', style: const TextStyle(color: _gris, fontSize: 14.5)),
      ],
      if (p != null && rango != null) ...[
        const SizedBox(height: 14),
        // El nivel, una vez: abre tu progreso (desafíos y XP). Las cifras están en el Panel.
        _NivelPastilla(nivel: p.level, rango: rango, vivo: vivo),
      ],
    ]);
  }
}

class _NivelPastilla extends StatefulWidget {
  const _NivelPastilla({required this.nivel, required this.rango, required this.vivo});

  final int nivel;
  final Rank rango;
  final PerfilVivo vivo;

  @override
  State<_NivelPastilla> createState() => _NivelPastillaState();
}

class _NivelPastillaState extends State<_NivelPastilla> {
  bool _abajo = false;

  @override
  Widget build(BuildContext context) {
    final fondo = Color.alphaBlend(widget.rango.color.withValues(alpha: 0.15), _blanco);
    return AnimatedScale(
      key: const ValueKey('d.progreso'),
      scale: _abajo ? 0.96 : 1,
      duration: Duration(milliseconds: _abajo ? 110 : 420),
      curve: _abajo ? Curves.easeOut : Curves.easeOutBack,
      child: Material(
        color: fondo,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            hojaPerfilSeda(context, widget.vivo, const SingleChildScrollView(child: ProgressSection()));
          },
          onHighlightChanged: (v) => setState(() => _abajo = v),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: widget.rango.color, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Nivel ${widget.nivel} · ${widget.rango.name}',
                      style: const TextStyle(color: _tinta, fontSize: 13.5, fontWeight: FontWeight.w500)),
                ),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right_rounded, size: 18, color: _gris),
            ]),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// La lista
// =============================================================================

class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto, {this.arriba = 26});

  final String texto;
  final double arriba;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, arriba, 16, 10),
        child: Text(texto, style: const TextStyle(color: _gris, fontSize: 13.5, fontWeight: FontWeight.w600, letterSpacing: 0.1)),
      );
}

/// Las filas de un grupo, cada una en su segmento blanco: la primera y la última, muy redondeadas por
/// fuera; entre medias, esquinas pequeñas y dos píxeles de papel.
class _Segmentos extends StatelessWidget {
  const _Segmentos({required this.filas});

  final List<_Entrada> filas;

  @override
  Widget build(BuildContext context) {
    const grande = Radius.circular(22);
    const pequena = Radius.circular(5);
    final n = filas.length;
    return Column(children: [
      for (var i = 0; i < n; i++) ...[
        if (i > 0) const SizedBox(height: 2),
        _Fila(
          key: ValueKey(filas[i].clave ?? 'ajuste.${filas[i].id}'),
          entrada: filas[i],
          radio: BorderRadius.vertical(top: i == 0 ? grande : pequena, bottom: i == n - 1 ? grande : pequena),
        ),
      ],
    ]);
  }
}

class _Fila extends StatelessWidget {
  const _Fila({super.key, required this.entrada, required this.radio});

  final _Entrada entrada;
  final BorderRadius radio;

  @override
  Widget build(BuildContext context) {
    final e = entrada;
    final Widget final_;
    if (e.interruptor != null && e.alCambiar != null) {
      final_ = _Interruptor(valor: e.interruptor!, alCambiar: e.alCambiar!, color: e.tono.icono);
    } else if (e.globo > 0) {
      final_ = Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          constraints: const BoxConstraints(minWidth: 22),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(color: _rojo.icono, borderRadius: BorderRadius.circular(99)),
          child: Text(e.globo > 9 ? '9+' : '${e.globo}',
              textAlign: TextAlign.center, style: const TextStyle(color: _blanco, fontSize: 12.5, fontWeight: FontWeight.w600)),
        ),
        const SizedBox(width: 4),
        const Icon(Icons.chevron_right_rounded, color: _grisClaro, size: 22),
      ]);
    } else {
      final_ = const Icon(Icons.chevron_right_rounded, color: _grisClaro, size: 22);
    }
    return Material(
      color: _blanco,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: radio),
      child: Builder(
        builder: (fila) => InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            e.alTocar(fila);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 9, 12, 9),
              child: Row(children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: e.tono.fondo, shape: BoxShape.circle),
                  child: Icon(e.icono, size: 19, color: e.tono.icono),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(e.titulo,
                      style: const TextStyle(color: _tinta, fontSize: 15.5, fontWeight: FontWeight.w500, height: 1.25)),
                ),
                // El valor, a la derecha y discreto (si lo hay).
                if (e.valor != null && e.valor!.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 124),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(e.valor!, maxLines: 1, style: const TextStyle(color: _gris, fontSize: 13.5)),
                    ),
                  ),
                ],
                const SizedBox(width: 6),
                final_,
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// El interruptor de Material 3 en el color de su fila, con la marca dentro cuando está activo.
class _Interruptor extends StatelessWidget {
  const _Interruptor({required this.valor, required this.alCambiar, required this.color});

  final bool valor;
  final ValueChanged<bool> alCambiar;
  final Color color;

  @override
  Widget build(BuildContext context) => Switch(
        value: valor,
        onChanged: (v) {
          HapticFeedback.selectionClick();
          alCambiar(v);
        },
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        thumbIcon: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Icon(Icons.check_rounded, size: 16, color: color) : null,
        ),
        activeThumbColor: _blanco,
        activeTrackColor: color,
        inactiveThumbColor: const Color(0xFF80858C),
        inactiveTrackColor: const Color(0xFFEDEEF0),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.transparent : const Color(0xFF80858C),
        ),
        trackOutlineWidth: const WidgetStatePropertyAll(1.6),
      );
}

class _Salir extends StatelessWidget {
  const _Salir();

  @override
  Widget build(BuildContext context) => Material(
        key: const ValueKey('ajuste.cerrar_sesion'),
        color: _rojo.fondo,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            confirmarCerrarSesion(context);
          },
          child: SizedBox(
            height: 52,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.logout_rounded, size: 19, color: _rojo.icono),
              const SizedBox(width: 8),
              Text('Cerrar sesión', style: TextStyle(color: _rojo.icono, fontSize: 15, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}
