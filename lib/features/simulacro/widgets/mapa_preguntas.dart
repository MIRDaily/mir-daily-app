// Mapa de preguntas del simulacro, a pantalla completa: cuántas llevas, una fila de cifras que resume y filtra
// a la vez, y la cuadrícula para saltar a cualquiera. De cinco en cinco, para que cada fila acabe en 5 o en 10 y
// un número se encuentre sin buscar. La lógica (conteos, filtros) vive en core/models/simulacro_tirada.dart.

import 'package:flutter/material.dart';

import '../../../core/models/simulacro_tirada.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/sticker/sticker.dart';
import 'examen.dart';

/// Abre el mapa. Devuelve la posición a la que se quiere saltar (0-based), o null si se cierra sin elegir.
///
/// Entra con un fundido corto: en un examen se abre y se cierra muchas veces.
Future<int?> abrirMapaPreguntas(
  BuildContext context, {
  required List<int?> answers,
  required Set<int> marcas,
  required int actual,
  List<bool?>? aciertos,
  ValueNotifier<int>? quedan,
}) {
  final quieto = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context).push<int>(PageRouteBuilder<int>(
    transitionDuration: quieto ? Duration.zero : const Duration(milliseconds: 220),
    reverseTransitionDuration: quieto ? Duration.zero : const Duration(milliseconds: 160),
    pageBuilder: (_, _, _) => MapaPreguntas(
      answers: answers,
      marcas: marcas,
      actual: actual,
      aciertos: aciertos,
      quedan: quedan,
    ),
    transitionsBuilder: (_, animacion, _, child) {
      final curva = CurvedAnimation(parent: animacion, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curva,
        child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(curva), child: child),
      );
    },
  ));
}

class MapaPreguntas extends StatefulWidget {
  final List<int?> answers;
  final Set<int> marcas;
  final int actual;

  /// En corrección inmediata, si cada pregunta ya corregida se acertó. null = sin corregir. En diferido no se
  /// pasa: el mapa no puede delatar nada antes de terminar.
  final List<bool?>? aciertos;

  /// En un examen, los segundos que quedan: el reloj se ve también aquí.
  final ValueNotifier<int>? quedan;

  const MapaPreguntas({
    super.key,
    required this.answers,
    required this.marcas,
    required this.actual,
    this.aciertos,
    this.quedan,
  });

  @override
  State<MapaPreguntas> createState() => _MapaPreguntasState();
}

class _MapaPreguntasState extends State<MapaPreguntas> {
  static const double _altoCelda = 52;
  static const double _hueco = 10;
  static const double _margenCuadricula = 6;

  FiltroMapa _filtro = FiltroMapa.todas;
  ScrollController? _scroll;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  void _filtrar(FiltroMapa f) {
    if (f == _filtro) return;
    setState(() => _filtro = f);
    if (_scroll?.hasClients ?? false) _scroll!.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final resumen = ResumenMapa.de(widget.answers, widget.marcas);
    final visibles = posicionesDelFiltro(_filtro, widget.answers, widget.marcas);
    final siguiente = siguientePendiente(widget.answers, widget.actual);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Cerrar el mapa',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(widget.quedan == null ? 'Mapa de preguntas' : 'Mapa'),
        actions: [
          if (widget.quedan != null)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(child: RelojDeExamen(quedan: widget.quedan!)),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 0), child: _progreso(resumen)),
                Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 10), child: _filtros(resumen)),
                Expanded(child: visibles.isEmpty ? _vacio() : _cuadricula(visibles)),
                if (siguiente != null && siguiente != widget.actual)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(siguiente),
                      child: const Text('Siguiente sin contestar'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _progreso(ResumenMapa r) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(children: [
            TextSpan(
              text: '${r.respondidas}',
              style: const TextStyle(color: kInk, fontWeight: FontWeight.w800, fontSize: 30, height: 1.1),
            ),
            TextSpan(
              text: ' de ${r.total} contestadas',
              style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600, fontSize: 15),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: r.total == 0 ? 0 : r.respondidas / r.total,
            minHeight: 6,
            backgroundColor: kHairline,
            valueColor: const AlwaysStoppedAnimation(AppColors.primary),
          ),
        ),
      ],
    );
  }

  /// Cuatro cifras del mismo ancho: dicen cómo vas y, al tocarlas, enseñan solo esas.
  Widget _filtros(ResumenMapa r) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kHairline, width: 1.5),
      ),
      child: Row(
        children: [
          _filtroDe(FiltroMapa.todas, 'Todas', r.total),
          _filtroDe(FiltroMapa.sinContestar, 'Sin contestar', r.sinResponder),
          _filtroDe(FiltroMapa.enBlanco, 'En blanco', r.enBlanco),
          _filtroDe(FiltroMapa.marcadas, 'Marcadas', r.marcadas),
        ],
      ),
    );
  }

  Widget _filtroDe(FiltroMapa f, String texto, int n) {
    final activo = _filtro == f;
    return Expanded(
      child: Semantics(
        button: true,
        selected: activo,
        label: '$texto, $n',
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey('filtro-${f.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _filtrar(f),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 9),
            decoration: BoxDecoration(
              color: activo ? AppColors.primary.withValues(alpha: 0.22) : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Text(
                  '$n',
                  style: TextStyle(
                    color: activo || n > 0 ? kInk : AppColors.textLight,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 2),
                // Encoge antes que partirse: con el texto del sistema grande no caben los cuatro.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    texto,
                    maxLines: 1,
                    style: TextStyle(
                      color: activo ? kInk : AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _vacio() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Text(
          switch (_filtro) {
            FiltroMapa.marcadas => 'No has marcado ninguna.\nUsa la bandera para volver luego a las dudosas.',
            FiltroMapa.enBlanco => 'No has dejado ninguna en blanco.',
            _ => 'No queda ninguna sin contestar.',
          },
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w500, fontSize: 14.5, height: 1.5),
        ),
      ),
    );
  }

  Widget _cuadricula(List<int> visibles) {
    return LayoutBuilder(
      builder: (context, espacio) {
        final columnas = espacio.maxWidth >= 600 ? 10 : 5;
        // Se abre enseñando la pregunta actual (con 210, la 150 cae muy abajo), hacia el centro y con una fila
        // entera arriba. Lo que se pase del final lo recorta el propio scroll.
        const fila = _altoCelda + _hueco;
        final filasEncima = widget.actual ~/ columnas - (espacio.maxHeight / fila / 2).floor();
        _scroll ??= ScrollController(initialScrollOffset: filasEncima <= 0 ? 0 : filasEncima * fila);
        return GridView.builder(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(20, _margenCuadricula, 20, 14),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columnas,
            mainAxisExtent: _altoCelda,
            mainAxisSpacing: _hueco,
            crossAxisSpacing: _hueco,
          ),
          itemCount: visibles.length,
          itemBuilder: (_, i) => _celda(visibles[i]),
        );
      },
    );
  }

  Widget _celda(int i) {
    final estado = estadoDe(widget.answers[i]);
    final acierto = widget.aciertos?[i];
    final marcada = widget.marcas.contains(i);
    final esActual = i == widget.actual;
    // Lo contestado, en un tono suave; lo ya corregido, en color lleno. El verde y el rojo solo significan
    // acierto y fallo: «contestada» no puede parecer ninguna de las dos.
    final (Color fondo, Color texto) = switch ((estado, acierto)) {
      (_, true) => (AppColors.success, Colors.white),
      (_, false) => (AppColors.error, Colors.white),
      (EstadoPregunta.respondida, _) => (AppColors.primary.withValues(alpha: 0.42), kInk),
      (EstadoPregunta.enBlanco, _) => (AppColors.warning.withValues(alpha: 0.5), kInk),
      (EstadoPregunta.sinResponder, _) => (Colors.white, AppColors.textSecondary),
    };
    final vacia = estado == EstadoPregunta.sinResponder;
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: 'Pregunta ${i + 1}, ${switch ((estado, acierto)) {
        (_, true) => 'acertada',
        (_, false) => 'fallada',
        (EstadoPregunta.respondida, _) => 'contestada',
        (EstadoPregunta.enBlanco, _) => 'en blanco',
        (EstadoPregunta.sinResponder, _) => 'sin contestar',
      }}${marcada ? ', marcada' : ''}${esActual ? ', la actual' : ''}',
      child: GestureDetector(
        key: ValueKey('celda-${i + 1}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).pop(i),
        child: Container(
          decoration: BoxDecoration(
            color: fondo,
            borderRadius: BorderRadius.circular(14),
            border: esActual
                ? Border.all(color: kInk, width: 2.5)
                : vacia
                    ? Border.all(color: kHairline, width: 1.5)
                    : null,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(
                '${i + 1}',
                textScaler: TextScaler.noScaling,
                style: TextStyle(color: texto, fontWeight: FontWeight.w700, fontSize: 16),
              ),
              if (marcada)
                Positioned(
                  top: esActual ? 1.5 : 4,
                  right: esActual ? 1.5 : 4,
                  child: Icon(Icons.flag_rounded, size: 13, color: acierto != null ? Colors.white : kInk),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
