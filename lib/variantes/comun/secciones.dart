import 'package:flutter/material.dart';

import '../../features/navigation/pestana_pedida.dart';

/// Las cinco secciones de la app. Cada variante decide cómo son y cómo se llega a ellas; lo que
/// tienen en común es esto.
enum Seccion { daily, studio, versus, panel, perfil }

extension SeccionX on Seccion {
  String get titulo => switch (this) {
        Seccion.daily => 'Daily',
        Seccion.studio => 'Studio',
        Seccion.versus => 'Versus',
        Seccion.panel => 'Panel',
        Seccion.perfil => 'Perfil',
      };

  IconData get icono => switch (this) {
        Seccion.daily => Icons.mark_email_unread_rounded,
        Seccion.studio => Icons.style_rounded,
        Seccion.versus => Icons.bolt_rounded,
        Seccion.panel => Icons.insights_rounded,
        Seccion.perfil => Icons.person_rounded,
      };
}

/// `pestanaPedida` habla en pestañas de la barra de siempre; las variantes, en secciones.
/// Premium lleva al Panel: es su parte viva (el escaparate cuelga del Perfil).
Seccion seccionDePestana(PestanaApp p) => switch (p) {
      PestanaApp.studio => Seccion.studio,
      PestanaApp.versus => Seccion.versus,
      PestanaApp.quiz => Seccion.daily,
      PestanaApp.premium => Seccion.panel,
      PestanaApp.perfil => Seccion.perfil,
    };

/// Lo que el armazón común necesita de cada variante: ir a una sección y subir un nivel.
///
/// La variante se engancha al montarse y se suelta al desmontarse. Al cambiar de variante, la nueva
/// se monta ANTES de que la vieja se tire (Flutter desmonta al final del fotograma), así que soltar
/// solo vale si el enganche sigue siendo de quien suelta: si no, la vieja dejaría sin puerto a la nueva.
///
/// Con [enRaiz] a `true` (el daily a la vista, nada abierto encima) el atrás de Android deja salir
/// de la app; si no, el armazón se lo pasa a [atras].
class PuertoVariante {
  Object? _dueno;
  void Function(Seccion destino)? _irA;
  VoidCallback? _atras;
  final ValueNotifier<bool> enRaiz = ValueNotifier<bool>(true);

  void enganchar(Object dueno, {required void Function(Seccion) irA, required VoidCallback atras}) {
    _dueno = dueno;
    _irA = irA;
    _atras = atras;
    // Una variante nueva se monta en el daily (la raíz). Se avisa al acabar el fotograma: el que
    // escucha (el PopScope del armazón) está por encima de quien se está montando, y marcarlo en
    // plena construcción no está permitido.
    if (!enRaiz.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (identical(_dueno, dueno)) enRaiz.value = true;
      });
    }
  }

  void soltar(Object dueno) {
    if (!identical(_dueno, dueno)) return;
    _dueno = null;
    _irA = null;
    _atras = null;
    enRaiz.value = true;
  }

  /// Lo pone la variante cada vez que cambia de nivel.
  void ponerEnRaiz(Object dueno, bool valor) {
    if (identical(_dueno, dueno)) enRaiz.value = valor;
  }

  void irA(Seccion s) => _irA?.call(s);
  void atras() => _atras?.call();

  void dispose() => enRaiz.dispose();
}

/// Una sección que se construye la primera vez que se ve y luego se conserva (su scroll, su estado),
/// con sus animaciones apagadas mientras no se ve. El hijo se construye UNA vez: que el armazón se
/// redibuje (porque cambia de sección o anima) no lo reconstruye.
class SeccionPerezosa extends StatefulWidget {
  const SeccionPerezosa({super.key, required this.vista, required this.activa, required this.builder});

  /// Montada y pintada.
  final bool vista;

  /// Sus tickers corren.
  final bool activa;
  final WidgetBuilder builder;

  @override
  State<SeccionPerezosa> createState() => _SeccionPerezosaState();
}

class _SeccionPerezosaState extends State<SeccionPerezosa> {
  Widget? _hijo;

  @override
  Widget build(BuildContext context) {
    if (_hijo == null && !widget.vista) return const SizedBox.shrink();
    _hijo ??= widget.builder(context);
    return TickerMode(
      enabled: widget.activa,
      child: Offstage(offstage: !widget.vista, child: _hijo),
    );
  }
}
