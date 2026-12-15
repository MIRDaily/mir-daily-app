import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/config/app_config.dart';
import 'tema_seda.dart';

/// Piezas de la bienvenida de la D (ver `bienvenida_seda.dart`). Estética de la D: papel cálido,
/// superficies blancas con sombra de luz, coral de la marca y muelles.

// =============================================================================
// El carné vivo
// =============================================================================

/// El carné de MIRDaily que se va rellenando mientras se contesta: nombre, usuario, avatar,
/// objetivo y curso. Es el hilo de toda la bienvenida, y en la celebración se queda en el centro.
///
/// Tiene SIEMPRE el mismo alto: lo que aún no se ha contestado sale en gris, en su sitio, así que
/// escribir o elegir no lo hace crecer.
class CarneVivo extends StatelessWidget {
  const CarneVivo({
    super.key,
    required this.nombre,
    required this.usuario,
    required this.avatarId,
    this.objetivo,
    this.curso,
    this.grande = false,
  });

  final String nombre;
  final String usuario;
  final int avatarId;
  final String? objetivo;
  final String? curso;

  /// La versión de la celebración: más aire y el avatar más grande.
  final bool grande;

  @override
  Widget build(BuildContext context) {
    final lado = grande ? 74.0 : 58.0;
    Widget dato(String? texto, String hueco, IconData icono) {
      final vacio = texto == null || texto.isEmpty;
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        switchInCurve: kCurvaSeda,
        transitionBuilder: (h, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.9, end: 1.0).animate(a), child: h)),
        child: Container(
          key: ValueKey(texto ?? '-$hueco'),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: vacio ? kFondoSeda : kAcentoSuaveSeda,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icono, size: 13, color: vacio ? kGrisClaroSeda : kAcentoProfundoSeda),
            const SizedBox(width: 4),
            Text(
              vacio ? hueco : texto,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: vacio ? kGrisClaroSeda : kAcentoProfundoSeda),
            ),
          ]),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.fromLTRB(grande ? 20 : 16, grande ? 20 : 14, grande ? 20 : 16, grande ? 18 : 14),
      decoration: BoxDecoration(
        color: kSuperficieSeda,
        borderRadius: BorderRadius.circular(grande ? 30 : 24),
        boxShadow: sombraSeda(grande ? 2.2 : 1.4),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          AvatarSeda(id: avatarId, lado: lado, anillo: true),
          SizedBox(width: grande ? 16 : 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                nombre.isEmpty ? 'Tu nombre' : nombre,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: TextStyle(
                  fontSize: grande ? 22 : 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: nombre.isEmpty ? kGrisClaroSeda : kTintaSeda,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '@${usuario.isEmpty ? 'usuario' : usuario}',
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: TextStyle(fontSize: 13.5, color: usuario.isEmpty ? kGrisClaroSeda : kGrisSeda),
              ),
            ]),
          ),
          // La marca, discreta, como en un carné de verdad.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(gradient: kDegradadoCoral, borderRadius: BorderRadius.circular(8)),
            child: const Text('MIR', style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
          ),
        ]),
        SizedBox(height: grande ? 16 : 12),
        SizedBox(
          height: 24,
          child: Row(children: [
            dato(objetivo, 'Objetivo', Icons.flag_rounded),
            const SizedBox(width: 6),
            Flexible(child: dato(curso, 'Curso', Icons.school_rounded)),
          ]),
        ),
      ]),
    );
  }
}

/// Un avatar del catálogo, redondo. Mientras carga (o si no hay red), un círculo coral suave con
/// una silueta: nunca un hueco.
class AvatarSeda extends StatelessWidget {
  const AvatarSeda({super.key, required this.id, required this.lado, this.anillo = false});

  final int id;
  final double lado;
  final bool anillo;

  @override
  Widget build(BuildContext context) {
    final relleno = Container(
      color: kAcentoSuaveSeda,
      alignment: Alignment.center,
      child: Icon(Icons.person_rounded, size: lado * 0.55, color: kAcentoSeda),
    );
    final imagen = ClipOval(
      child: SizedBox(
        width: lado,
        height: lado,
        child: Image.network(
          AppConfig.avatarUrl(id),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => relleno,
          frameBuilder: (context, hijo, frame, sincrono) =>
              sincrono || frame != null ? hijo : relleno,
        ),
      ),
    );
    if (!anillo) return imagen;
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: kDegradadoCoral),
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: const BoxDecoration(shape: BoxShape.circle, color: kSuperficieSeda),
        child: imagen,
      ),
    );
  }
}

// =============================================================================
// Barra de arriba
// =============================================================================

/// El progreso: tantos trazos como pasos, que se llenan de coral con un muelle.
class ProgresoBienvenida extends StatelessWidget {
  const ProgresoBienvenida({super.key, required this.actual, required this.total});

  /// 0..total-1.
  final int actual;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Paso ${actual + 1} de $total',
      child: Row(children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Container(
              height: 5,
              decoration: BoxDecoration(color: kLineaSeda, borderRadius: BorderRadius.circular(3)),
              alignment: Alignment.centerLeft,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: i <= actual ? 1 : 0),
                duration: const Duration(milliseconds: 560),
                curve: kCurvaSeda,
                builder: (_, v, __) => FractionallySizedBox(
                  widthFactor: v.clamp(0.0, 1.0),
                  child: Container(decoration: BoxDecoration(gradient: kDegradadoCoral, borderRadius: BorderRadius.circular(3))),
                ),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

/// Un botón redondo de cristal (atrás).
class BotonRedondoSeda extends StatelessWidget {
  const BotonRedondoSeda({super.key, required this.icono, required this.onTap, required this.etiqueta});

  final IconData icono;
  final VoidCallback onTap;
  final String etiqueta;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: etiqueta,
        child: Pulsable(
          onTap: onTap,
          escala: 0.9,
          child: ClipOval(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.72),
                  border: Border.all(color: Colors.white),
                ),
                child: Icon(icono, size: 22, color: kTintaSeda),
              ),
            ),
          ),
        ),
      );
}

/// Un enlace de texto de la D («Más tarde», «Quitar»…), con su muelle al pulsar. En lugar de
/// `TextButton`, que pinta con la letra de su tema y no con la de la D.
class EnlaceSeda extends StatelessWidget {
  const EnlaceSeda({super.key, required this.texto, required this.onTap, this.color = kGrisSeda});

  final String texto;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: onTap != null,
        child: Pulsable(
          onTap: onTap,
          escala: 0.94,
          haptica: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(texto, style: TextStyle(color: onTap == null ? kGrisClaroSeda : color, fontWeight: FontWeight.w600, fontSize: 14.5)),
          ),
        ),
      );
}

// =============================================================================
// Campos y opciones
// =============================================================================

/// Un campo de texto de la D: superficie blanca, etiqueta pequeña encima del texto y un borde coral
/// cuando tiene el foco.
class CampoSeda extends StatefulWidget {
  const CampoSeda({
    super.key,
    required this.etiqueta,
    required this.controlador,
    this.pista,
    this.prefijo,
    this.final_,
    this.onChanged,
    this.autofocus = false,
    this.accion = TextInputAction.next,
    this.alEnviar,
    this.formateadores,
    this.mayusculas = TextCapitalization.none,
  });

  final String etiqueta;
  final TextEditingController controlador;
  final String? pista;
  final String? prefijo;
  final Widget? final_;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final TextInputAction accion;
  final VoidCallback? alEnviar;
  final List<TextInputFormatter>? formateadores;
  final TextCapitalization mayusculas;

  @override
  State<CampoSeda> createState() => _CampoSedaState();
}

class _CampoSedaState extends State<CampoSeda> {
  final FocusNode _foco = FocusNode();

  @override
  void initState() {
    super.initState();
    _foco.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _foco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enfocado = _foco.hasFocus;
    return GestureDetector(
      onTap: _foco.requestFocus,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
        decoration: BoxDecoration(
          color: kSuperficieSeda,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: enfocado ? kAcentoSeda : kLineaSeda, width: enfocado ? 1.6 : 1),
          boxShadow: enfocado
              ? [BoxShadow(color: kAcentoSeda.withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 6))]
              : sombraSeda(0.6),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.etiqueta,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: enfocado ? kAcentoProfundoSeda : kGrisSeda)),
          Row(children: [
            if (widget.prefijo != null)
              Text(widget.prefijo!, style: const TextStyle(fontSize: 18, color: kGrisSeda, fontWeight: FontWeight.w500)),
            Expanded(
              child: TextField(
                controller: widget.controlador,
                focusNode: _foco,
                autofocus: widget.autofocus,
                onChanged: widget.onChanged,
                textInputAction: widget.accion,
                onSubmitted: (_) => widget.alEnviar?.call(),
                inputFormatters: widget.formateadores,
                textCapitalization: widget.mayusculas,
                autocorrect: false,
                enableSuggestions: false,
                cursorColor: kAcentoOscuroSeda,
                style: const TextStyle(fontSize: 18, color: kTintaSeda, fontWeight: FontWeight.w500),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 6),
                  hintText: widget.pista,
                  hintStyle: const TextStyle(color: kGrisClaroSeda, fontWeight: FontWeight.w400),
                ),
              ),
            ),
            if (widget.final_ != null) widget.final_!,
          ]),
        ]),
      ),
    );
  }
}

/// Una línea de ayuda bajo un campo, de alto fijo: cambiar de mensaje no mueve nada.
class AyudaSeda extends StatelessWidget {
  const AyudaSeda({super.key, required this.texto, this.tono = TonoAyuda.neutro});

  final String texto;
  final TonoAyuda tono;

  @override
  Widget build(BuildContext context) {
    final color = switch (tono) {
      TonoAyuda.neutro => kGrisSeda,
      TonoAyuda.bien => const Color(0xFF3E8A5A),
      TonoAyuda.mal => kAcentoProfundoSeda,
    };
    return SizedBox(
      height: 34,
      child: Padding(
        padding: const EdgeInsets.only(left: 6, top: 6),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topLeft, children: [...previos, if (actual != null) actual]),
          child: Text(texto, key: ValueKey(texto), maxLines: 2, style: TextStyle(fontSize: 12, height: 1.3, color: color)),
        ),
      ),
    );
  }
}

enum TonoAyuda { neutro, bien, mal }

/// Lo que dice el campo del usuario a la derecha: comprobando, libre o cogido. Siempre del mismo
/// tamaño.
class EstadoCampo extends StatelessWidget {
  const EstadoCampo({super.key, required this.estado});

  /// null = nada; 'comprobando' | 'libre' | 'cogido'.
  final String? estado;

  @override
  Widget build(BuildContext context) {
    final Widget hijo = switch (estado) {
      'comprobando' => const SizedBox(
          key: ValueKey('c'),
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2, color: kAcentoSeda),
        ),
      'libre' => Container(
          key: const ValueKey('l'),
          width: 24,
          height: 24,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF5FA777)),
          child: const Icon(Icons.check_rounded, size: 16, color: Colors.white),
        ),
      'cogido' => Container(
          key: const ValueKey('x'),
          width: 24,
          height: 24,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: kAcentoOscuroSeda),
          child: const Icon(Icons.close_rounded, size: 16, color: Colors.white),
        ),
      _ => const SizedBox(key: ValueKey('-'), width: 24, height: 24),
    };
    return SizedBox(
      width: 28,
      height: 28,
      child: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 360),
          switchInCurve: Curves.elasticOut,
          transitionBuilder: (h, a) => ScaleTransition(scale: a, child: h),
          child: hijo,
        ),
      ),
    );
  }
}

/// Una respuesta grande (el objetivo): icono, título y frase; al elegirla se tiñe de coral y su
/// marca entra con un muelle.
class OpcionSeda extends StatelessWidget {
  const OpcionSeda({
    super.key,
    required this.titulo,
    required this.frase,
    required this.icono,
    required this.elegida,
    required this.onTap,
  });

  final String titulo;
  final String frase;
  final IconData icono;
  final bool elegida;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: elegida,
      child: Pulsable(
        onTap: onTap,
        escala: 0.975,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          decoration: BoxDecoration(
            color: elegida ? kAcentoSuaveSeda : kSuperficieSeda,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: elegida ? kAcentoSeda : Colors.transparent, width: 1.6),
            boxShadow: elegida
                ? [BoxShadow(color: kAcentoSeda.withValues(alpha: 0.22), blurRadius: 20, offset: const Offset(0, 8))]
                : sombraSeda(),
          ),
          child: Row(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: elegida ? null : kAcentoSuaveSeda,
                gradient: elegida ? kDegradadoCoral : null,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(icono, color: elegida ? Colors.white : kAcentoProfundoSeda, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(titulo, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: kTintaSeda, letterSpacing: -0.2)),
                const SizedBox(height: 2),
                Text(frase, style: const TextStyle(fontSize: 13, color: kGrisSeda)),
              ]),
            ),
            const SizedBox(width: 8),
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: elegida ? kAcentoOscuroSeda : Colors.transparent,
                border: Border.all(color: elegida ? kAcentoOscuroSeda : kLineaSeda, width: 2),
              ),
              child: AnimatedScale(
                scale: elegida ? 1 : 0,
                duration: const Duration(milliseconds: 420),
                curve: Curves.elasticOut,
                child: const Icon(Icons.check_rounded, size: 15, color: Colors.white),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Una pastilla elegible (el curso).
class PastillaSeda extends StatelessWidget {
  const PastillaSeda({super.key, required this.texto, required this.elegida, required this.onTap});

  final String texto;
  final bool elegida;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: elegida,
        child: Pulsable(
          onTap: onTap,
          escala: 0.92,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOut,
            // Sin `alignment`: con él, un Container se estira a todo el ancho que le dejan.
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: elegida ? null : kSuperficieSeda,
              gradient: elegida ? kDegradadoCoral : null,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: elegida ? Colors.transparent : kLineaSeda),
              boxShadow: elegida
                  ? [BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4))]
                  : null,
            ),
            child: Text(texto,
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: elegida ? Colors.white : kTintaSeda)),
          ),
        ),
      );
}

/// Una fila que abre una elección (especialidad, universidad): rótulo, lo elegido y una flecha.
class FilaEleccionSeda extends StatelessWidget {
  const FilaEleccionSeda({
    super.key,
    required this.rotulo,
    required this.valor,
    required this.icono,
    required this.onTap,
    this.hueco = 'Elegir',
  });

  final String rotulo;
  final String? valor;
  final IconData icono;
  final VoidCallback onTap;
  final String hueco;

  @override
  Widget build(BuildContext context) {
    final vacio = valor == null || valor!.isEmpty;
    return Semantics(
      button: true,
      label: rotulo,
      value: valor,
      child: Pulsable(
        onTap: onTap,
        escala: 0.98,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            color: kSuperficieSeda,
            borderRadius: BorderRadius.circular(18),
            boxShadow: sombraSeda(0.8),
          ),
          child: Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: kAcentoSuaveSeda, borderRadius: BorderRadius.circular(12)),
              child: Icon(icono, size: 20, color: kAcentoProfundoSeda),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(rotulo, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: kGrisSeda)),
                const SizedBox(height: 1),
                Text(
                  vacio ? hueco : valor!,
                  maxLines: 2,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: vacio ? kGrisClaroSeda : kTintaSeda),
                ),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: kGrisClaroSeda),
          ]),
        ),
      ),
    );
  }
}

// =============================================================================
// Buscador en hoja
// =============================================================================

/// Una elección de una lista larga (especialidades, universidades) en una hoja de la D, con
/// buscador que ignora tildes y mayúsculas. Devuelve el elegido; `quitar` vacía la elección.
Future<({T? valor, bool quitar, bool otro})?> elegirEnHojaSeda<T>(
  BuildContext context, {
  required String titulo,
  required List<T> opciones,
  required String Function(T) nombre,
  T? actual,
  String? otro,
}) {
  return showModalBottomSheet<({T? valor, bool quitar, bool otro})>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0xFF3A1F1A).withValues(alpha: 0.28),
    builder: (_) => _HojaBuscador<T>(titulo: titulo, opciones: opciones, nombre: nombre, actual: actual, otro: otro),
  );
}

String _sinTildes(String s) {
  const de = 'áàäâéèëêíìïîóòöôúùüûñç';
  const a = 'aaaaeeeeiiiioooouuuunc';
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = de.indexOf(c);
    b.write(i < 0 ? c : a[i]);
  }
  return b.toString();
}

class _HojaBuscador<T> extends StatefulWidget {
  const _HojaBuscador({required this.titulo, required this.opciones, required this.nombre, this.actual, this.otro});

  final String titulo;
  final List<T> opciones;
  final String Function(T) nombre;
  final T? actual;
  final String? otro;

  @override
  State<_HojaBuscador<T>> createState() => _HojaBuscadorState<T>();
}

class _HojaBuscadorState<T> extends State<_HojaBuscador<T>> {
  final TextEditingController _busca = TextEditingController();

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _sinTildes(_busca.text.trim());
    final lista = q.isEmpty ? widget.opciones : widget.opciones.where((o) => _sinTildes(widget.nombre(o)).contains(q)).toList();
    final alto = MediaQuery.sizeOf(context).height * 0.78;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        height: alto,
        decoration: const BoxDecoration(
          color: kFondoSeda,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(children: [
          const SizedBox(height: 10),
          Container(width: 38, height: 4.5, decoration: BoxDecoration(color: kLineaSeda, borderRadius: BorderRadius.circular(3))),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 12, 6),
            child: Row(children: [
              Expanded(
                child: Text(widget.titulo,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: kTintaSeda, letterSpacing: -0.3)),
              ),
              if (widget.actual != null)
                EnlaceSeda(
                  texto: 'Quitar',
                  color: kAcentoProfundoSeda,
                  onTap: () => Navigator.of(context).pop((valor: null, quitar: true, otro: false)),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: kSuperficieSeda, borderRadius: BorderRadius.circular(16), boxShadow: sombraSeda(0.6)),
              child: Row(children: [
                const Icon(Icons.search_rounded, color: kGrisSeda, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _busca,
                    onChanged: (_) => setState(() {}),
                    cursorColor: kAcentoOscuroSeda,
                    style: const TextStyle(fontSize: 15.5, color: kTintaSeda),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText: 'Buscar',
                      hintStyle: TextStyle(color: kGrisClaroSeda),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
              children: [
                if (widget.otro != null)
                  _filaHoja(
                    texto: widget.otro!,
                    icono: Icons.edit_rounded,
                    elegida: false,
                    onTap: () => Navigator.of(context).pop((valor: null, quitar: false, otro: true)),
                  ),
                if (lista.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(28),
                    child: Text('Nada con ese nombre.', textAlign: TextAlign.center, style: TextStyle(color: kGrisSeda)),
                  ),
                for (final o in lista)
                  _filaHoja(
                    texto: widget.nombre(o),
                    elegida: o == widget.actual,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(context).pop((valor: o, quitar: false, otro: false));
                    },
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _filaHoja({required String texto, required bool elegida, required VoidCallback onTap, IconData? icono}) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
          child: Row(children: [
            if (icono != null) ...[Icon(icono, size: 18, color: kAcentoProfundoSeda), const SizedBox(width: 10)],
            Expanded(
              child: Text(texto,
                  style: TextStyle(
                    fontSize: 15,
                    color: icono != null ? kAcentoProfundoSeda : kTintaSeda,
                    fontWeight: elegida || icono != null ? FontWeight.w600 : FontWeight.w400,
                  )),
            ),
            if (elegida) const Icon(Icons.check_rounded, color: kAcentoOscuroSeda, size: 20),
          ]),
        ),
      );
}

// =============================================================================
// Bienvenida y celebración
// =============================================================================

/// Una frase que entra palabra a palabra: cada una sube un poco y pasa de desenfocada a nítida.
class FraseEntrante extends StatelessWidget {
  const FraseEntrante({
    super.key,
    required this.texto,
    required this.progreso,
    required this.estilo,
    this.desde = 0,
    this.hasta = 1,
  });

  final String texto;
  final Animation<double> progreso;
  final TextStyle estilo;

  /// El tramo de [progreso] en el que entra esta frase.
  final double desde;
  final double hasta;

  @override
  Widget build(BuildContext context) {
    final palabras = texto.split(' ');
    // Para un lector de pantalla, la frase entera y no palabra a palabra.
    return Semantics(
      label: texto,
      excludeSemantics: true,
      child: AnimatedBuilder(
      animation: progreso,
      builder: (context, _) {
        final p = ((progreso.value - desde) / (hasta - desde)).clamp(0.0, 1.0);
        return Wrap(children: [
          for (final (i, w) in palabras.indexed)
            () {
              final ini = i / (palabras.length + 1.5);
              final v = kCurvaSeda.transform(((p - ini) / 0.45).clamp(0.0, 1.0));
              final blur = 8 * (1 - v);
              final palabra = ImageFiltered(
                enabled: blur > 0.3,
                imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: Text('$w${i < palabras.length - 1 ? ' ' : ''}', style: estilo),
              );
              return Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: palabra));
            }(),
        ]);
      },
      ),
    );
  }
}

/// El trazo coral «a mano» que subraya una palabra: se dibuja una vez.
class TrazoAMano extends StatelessWidget {
  const TrazoAMano({super.key, required this.progreso, this.ancho = 150});

  final Animation<double> progreso;
  final double ancho;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: ancho,
        height: 16,
        child: CustomPaint(painter: _Trazo(progreso)),
      );
}

class _Trazo extends CustomPainter {
  _Trazo(this.p) : super(repaint: p);

  final Animation<double> p;

  @override
  void paint(Canvas canvas, Size size) {
    final v = Curves.easeInOutCubic.transform(p.value.clamp(0.0, 1.0));
    if (v <= 0) return;
    final w = size.width, h = size.height;
    final camino = Path()
      ..moveTo(w * 0.02, h * 0.62)
      ..cubicTo(w * 0.28, h * 0.30, w * 0.62, h * 0.95, w * 0.98, h * 0.42);
    final medida = camino.computeMetrics().first;
    canvas.drawPath(
      medida.extractPath(0, medida.length * v),
      Paint()
        ..color = kAcentoSeda
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _Trazo old) => false;
}

/// El estallido coral de la celebración: puntos que salen del centro, frenan, caen un poco y se
/// apagan. Una sola vez.
class Estallido extends StatelessWidget {
  const Estallido({super.key, required this.progreso});

  final Animation<double> progreso;

  @override
  Widget build(BuildContext context) => IgnorePointer(child: CustomPaint(painter: _Estallido(progreso), size: Size.infinite));
}

class _Estallido extends CustomPainter {
  _Estallido(this.p) : super(repaint: p);

  final Animation<double> p;

  static final List<(double angulo, double alcance, double radio, Color color)> _puntos = () {
    final r = math.Random(7);
    const colores = [kAcentoSeda, kAcentoOscuroSeda, Color(0xFFF3C7A8), Color(0xFFF7D9CF), kAcentoProfundoSeda];
    return [
      for (var i = 0; i < 34; i++)
        (
          (i / 34) * math.pi * 2 + r.nextDouble() * 0.3,
          120 + r.nextDouble() * 150,
          2.5 + r.nextDouble() * 4.5,
          colores[i % colores.length],
        ),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final t = p.value;
    if (t <= 0 || t >= 1) return;
    final centro = size.center(Offset.zero);
    final salida = Curves.easeOutCubic.transform(t);
    final caida = 60 * t * t;
    final apagado = 1 - Curves.easeIn.transform(((t - 0.45) / 0.55).clamp(0.0, 1.0));
    for (final (angulo, alcance, radio, color) in _puntos) {
      final o = centro + Offset(math.cos(angulo), math.sin(angulo)) * alcance * salida + Offset(0, caida);
      canvas.drawCircle(o, radio * (1 - 0.3 * t), Paint()..color = color.withValues(alpha: apagado));
    }
  }

  @override
  bool shouldRepaint(covariant _Estallido old) => false;
}
