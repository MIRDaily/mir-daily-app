import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../shared/sticker/sticker.dart';
import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import 'cabecera_compacta.dart';
import 'orden_nuevo.dart';

/// Piezas comunes del orden nuevo (ver `orden_nuevo.dart`): las usan las pantallas de dentro de
/// Studio cuando el interruptor está encendido, para que todas se ordenen igual. Estilo pegatina,
/// el de siempre; lo que cambia es el orden y que nada salte.

/// Cabecera de una herramienta: título en una línea, una frase corta y las acciones a la derecha.
///
/// Sustituye a `StickerHero` en el orden nuevo. La diferencia:
///  - no entra deslizándose cada vez que se abre la pantalla (era lo primero que se movía);
///  - sin distintivo encima del título, y el título en una línea: ocupa la mitad de alto, así que
///    la lista, que es lo que se viene a tocar, se ve sin bajar;
///  - el alto no depende de los datos: lo que llega tarde no la hace crecer.
///
/// Con la cabecera compacta ([enBarra], ver `cabecera_compacta.dart`) el título y las acciones van
/// en la barra de arriba ([TituloBarraOrden] y [accionesBarraOrden]) y aquí solo queda la frase.
class CabeceraOrden extends StatelessWidget {
  const CabeceraOrden({super.key, required this.titulo, this.frase, this.acciones = const [], this.enBarra = false});

  final String titulo;

  /// Una frase corta que quepa en una o dos líneas sin cortarse.
  final String? frase;

  /// A la derecha del título: botones de icono o una cifra. Siempre los mismos, con datos o sin.
  final List<Widget> acciones;

  /// El título y las acciones ya están en la barra de arriba: aquí, solo la frase.
  final bool enBarra;

  @override
  Widget build(BuildContext context) {
    if (enBarra) {
      if (frase == null) return const SizedBox(height: 6);
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Text(frase!, style: const TextStyle(fontSize: 14.5, height: 1.4, color: kMuted)),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Alto fijo (el de un botón de icono): una cifra que llega tarde no la hace crecer.
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                titulo,
                maxLines: 1,
                style: const TextStyle(fontSize: 28, height: 1.1, fontWeight: FontWeight.w900, letterSpacing: -0.7, color: kInk),
              ),
            ),
          ),
          for (final (i, a) in acciones.indexed) ...[
            SizedBox(width: i == 0 ? 12 : 8),
            a,
          ],
          ]),
        ),
        if (frase != null) ...[
          const SizedBox(height: 6),
          Text(frase!, style: const TextStyle(fontSize: 14.5, height: 1.4, color: kMuted)),
        ],
      ]),
    );
  }
}

/// Si la cabecera de esta herramienta va en la barra de arriba: con el orden nuevo y la cabecera
/// compacta encendidos (ver `cabecera_compacta.dart`). Quien no tenga barra (los dos paneles de la
/// tablet) no la pone, aunque esto diga que sí.
bool cabeceraEnBarra(BuildContext context) => OrdenNuevo.de(context) && CabeceraCompacta.de(context);

/// El título de una herramienta en la barra de arriba, junto a la flecha, con la cabecera compacta.
/// El mismo trazo que el de [CabeceraOrden], un poco menor para la barra; si no cabe, se encoge
/// (nunca se corta ni salta de línea).
class TituloBarraOrden extends StatelessWidget {
  const TituloBarraOrden(this.titulo, {super.key});

  final String titulo;

  @override
  Widget build(BuildContext context) {
    // La fuente, la del tema: dentro de la barra, el texto hereda el estilo de título de la AppBar,
    // que no la trae (saldría en la del sistema).
    final fuente = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    return Align(
      alignment: Alignment.centerLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          titulo,
          maxLines: 1,
          style: TextStyle(
            fontFamily: fuente,
            fontSize: 24,
            height: 1.1,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.6,
            color: kInk,
          ),
        ),
      ),
    );
  }
}

/// Las acciones de la cabecera de una herramienta, para `AppBar.actions` con la cabecera compacta:
/// con la misma separación que en la cabecera y el último a ras del margen del contenido.
List<Widget> accionesBarraOrden(List<Widget> acciones, {double margen = 20}) => [
      for (final (i, a) in acciones.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        a,
      ],
      SizedBox(width: margen),
    ];

/// La barra de arriba de una herramienta con la cabecera compacta: la flecha (o [leading]), el título
/// y las acciones de su cabecera en una sola fila, fija al desplazarse. Del color del fondo y sin
/// sombra ni tinte, como las barras del orden nuevo. [margen]: lo que queda a la derecha del último
/// botón (menos para un `IconButton`, que ya lleva su aire alrededor).
AppBar barraOrden({required String titulo, List<Widget> acciones = const [], Widget? leading, double margen = 20}) =>
    AppBar(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      leading: leading,
      centerTitle: false,
      titleSpacing: 0,
      title: TituloBarraOrden(titulo),
      actions: accionesBarraOrden(acciones, margen: margen),
    );

/// El sitio de lo que está cargando, del mismo alto mientras llega: sin cajas falsas que luego no
/// coinciden con lo de verdad. Si tarda, un indicador pequeño y centrado (no antes de
/// [_espera], para que una carga rápida no parpadee).
class EsperaOrden extends StatefulWidget {
  const EsperaOrden({super.key, this.alto = 320});

  final double alto;

  @override
  State<EsperaOrden> createState() => _EsperaOrdenState();
}

class _EsperaOrdenState extends State<EsperaOrden> {
  static const Duration _espera = Duration(milliseconds: 450);
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(_espera, () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.alto,
      child: Center(
        child: AnimatedOpacity(
          opacity: _visible ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          child: const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: kAccent),
          ),
        ),
      ),
    );
  }
}

/// Lo que ha cargado aparece de una vez, fundiéndose en su sitio: sin deslizar, sin escalar y sin
/// cascada. Solo la primera vez que se monta; una recarga ya no anima.
class AparicionOrden extends StatefulWidget {
  const AparicionOrden({super.key, required this.child});

  final Widget child;

  @override
  State<AparicionOrden> createState() => _AparicionOrdenState();
}

class _AparicionOrdenState extends State<AparicionOrden> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 240))
    ..forward();
  late final Animation<double> _opacidad = CurvedAnimation(parent: _c, curve: Curves.easeOut);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: _opacidad, child: widget.child);
}

/// Lo último que cargó cada pantalla, en memoria y por cuenta, para que al volver a abrirla se vea
/// al instante y se refresque por detrás. Solo la primera visita de la sesión espera a la red.
///
/// No se guarda en disco ni sobrevive a cerrar la app, y va separado por usuario: al cambiar de
/// cuenta no se ve nada del anterior.
class RecuerdoOrden {
  RecuerdoOrden._();

  static final Map<String, Object?> _datos = {};

  static String _clave(BuildContext context, String clave) {
    final usuario = Provider.of<AuthProvider?>(context, listen: false)?.userId ?? '-';
    return '$usuario/$clave';
  }

  static T? leer<T>(BuildContext context, String clave) {
    final v = _datos[_clave(context, clave)];
    return v is T ? v : null;
  }

  static void guardar(BuildContext context, String clave, Object? valor) => _datos[_clave(context, clave)] = valor;

  /// Para los tests.
  static void olvidarTodo() => _datos.clear();
}
