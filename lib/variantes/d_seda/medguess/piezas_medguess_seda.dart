// Las piezas del MedGuess de la D: el término, los seis huecos de intentos, la fila donde se
// escribe, el teclado y la pista. La pantalla que las ordena está en medguess_seda.dart.
//
// Un mismo código de color en todas (y en la hoja de «Cómo se juega»):
//  - coral lleno: la letra está en el término y este intento la destapa;
//  - coral suave: está, pero ya se sabía;
//  - apagada: no está.
// En el término, una casilla destapada sube (blanca, con su raya coral) y una oculta queda hundida.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/models/medguess.dart';
import '../ruta_seda.dart' show CurvaMuelle;
import '../tema_seda.dart';

/// Lo que tarda en voltearse cada casilla del intento y el desfase entre una y la siguiente.
const int msVolteoMedGuess = 360;
const int msEntreCasillasMedGuess = 120;
const int msReveladoMedGuess = msEntreCasillasMedGuess * (largoIntentoMedGuess - 1) + msVolteoMedGuess;

/// Cuándo enciende el término la letra [i] del intento: a mitad de su volteo.
int retrasoLetraMedGuess(int i) => i * msEntreCasillasMedGuess + msVolteoMedGuess ~/ 2;

/// El hueco hundido de una letra aún oculta.
const Color kHuecoMedGuess = Color(0xFFEFE7E2);

/// El fondo de la zona de juego (fila y teclado): un punto más hondo que el papel, para que las
/// teclas blancas se lean como teclas.
const Color kBandejaMedGuess = Color(0xFFF3EDE9);

const Color _bordeVacio = Color(0xFFE2D7D1);
const Color _ausente = Color(0xFFE6DFDA);

const CurvaMuelle _muelle = CurvaMuelle(amortiguacion: 0.55);

const Map<String, String> _tildes = {'Á': 'A', 'É': 'E', 'Í': 'I', 'Ó': 'O', 'Ú': 'U', 'Ü': 'U', 'Ñ': 'N'};

String _sinTilde(String c) {
  final m = c.toUpperCase();
  return _tildes[m] ?? m;
}

final RegExp _letra = RegExp(r'[A-Za-zÁÉÍÓÚÜÑáéíóúüñ]');

/* ════════════════════════════════════════════════════════════════════════
   El término
═══════════════════════════════════════════════════════════════════════════ */

/// Una casilla del término tal como se pinta.
class FichaTermino {
  const FichaTermino({required this.indice, required this.caracter, required this.esLetra, required this.descubierta});

  /// Su posición en el término (la clave de sus animaciones).
  final int indice;

  /// null mientras está oculta.
  final String? caracter;
  final bool esLetra;

  /// La destapó quien juega. Al perder se enseña el término entero y las que no destapó salen en gris.
  final bool descubierta;
}

/// Las casillas de un término, por palabras (una palabra no se parte de línea). Con [jugando], el
/// término completo NO se usa aunque ya se sepa: mientras se voltea el último intento, la partida
/// todavía se ve como estaba.
List<List<FichaTermino>> fichasDeTermino(TerminoMedGuess t, {bool jugando = false}) {
  final completo = jugando ? null : t.completo;
  final fuente = completo ?? t.mascara;
  final out = <List<FichaTermino>>[];
  var palabra = <FichaTermino>[];
  for (var i = 0; i < fuente.length; i++) {
    final c = fuente[i];
    if (c == ' ') {
      if (palabra.isNotEmpty) out.add(palabra);
      palabra = [];
      continue;
    }
    final oculta = i < t.mascara.length ? t.mascara[i] == '_' : completo == null;
    palabra.add(FichaTermino(
      indice: i,
      caracter: completo == null && oculta ? null : c.toUpperCase(),
      esLetra: oculta || _letra.hasMatch(c),
      descubierta: !oculta,
    ));
  }
  if (palabra.isNotEmpty) out.add(palabra);
  return out;
}

bool _completo(List<List<FichaTermino>> palabras) => palabras.every((p) => p.every((f) => !f.esLetra || f.descubierta));

/// Las casillas del término que destapa [intento] (el que acaba de pasar de [antes] a [ahora]) y
/// cuándo se enciende cada una: cuando se voltea la letra del intento que la destapa. La clave es
/// «término:posición».
Map<String, int> destapadasPorIntento(EstadoMedGuess antes, EstadoMedGuess ahora, IntentoMedGuess intento) {
  final out = <String, int>{};
  for (var t = 0; t < ahora.terminos.length; t++) {
    final previa = t < antes.terminos.length ? antes.terminos[t].mascara : '';
    final nueva = ahora.terminos[t].mascara;
    for (var i = 0; i < nueva.length; i++) {
      final estabaOculta = i >= previa.length || previa[i] == '_';
      if (!estabaOculta || nueva[i] == '_' || !_letra.hasMatch(nueva[i])) continue;
      final j = intento.palabra.indexOf(_sinTilde(nueva[i]));
      out['$t:$i'] = retrasoLetraMedGuess(j < 0 ? largoIntentoMedGuess - 1 : j);
    }
  }
  return out;
}

/// El término oculto (y sus sinónimos, más pequeños). Es lo que se quiere destapar, así que manda en
/// la pantalla.
class TerminoSeda extends StatelessWidget {
  const TerminoSeda({
    super.key,
    required this.estado,
    this.jugando = false,
    this.destapadas = const {},
    this.ciclo = 0,
    this.ola = false,
    this.mostrarFalladas = false,
    this.compacto = false,
  });

  final EstadoMedGuess estado;

  /// En un móvil bajo, todo un punto más pequeño.
  final bool compacto;

  /// Ver [fichasDeTermino].
  final bool jugando;

  /// Las casillas que se encienden ahora, con su retraso (ver [destapadasPorIntento]).
  final Map<String, int> destapadas;

  /// Cambia con cada intento: reinicia las animaciones de [destapadas].
  final int ciclo;

  /// Recién resuelto: el término completo se enciende en ola.
  final bool ola;

  /// Recién terminada: las letras que no se destaparon aparecen una tras otra, en gris.
  final bool mostrarFalladas;

  @override
  Widget build(BuildContext context) {
    final terminos = estado.terminos;
    if (terminos.isEmpty) {
      return const Text('Término médico del día', style: TextStyle(color: kGrisSeda, fontSize: 15));
    }
    return LayoutBuilder(
      builder: (context, cons) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var t = 0; t < terminos.length; t++) ...[
            if (t == 1)
              Padding(
                padding: EdgeInsets.fromLTRB(0, compacto ? 10 : 16, 0, compacto ? 6 : 8),
                child: const Text('o también', style: TextStyle(color: kGrisSeda, fontSize: 12.5)),
              )
            else if (t > 1)
              const SizedBox(height: 10),
            _Termino(
              indice: t,
              palabras: fichasDeTermino(terminos[t], jugando: jugando),
              ancho: cons.maxWidth,
              principal: t == 0,
              compacto: compacto,
              jugando: jugando,
              terminada: !jugando && estado.terminado,
              destapadas: destapadas,
              ciclo: ciclo,
              ola: ola,
              mostrarFalladas: mostrarFalladas,
            ),
          ],
        ],
      ),
    );
  }
}

class _Termino extends StatelessWidget {
  const _Termino({
    required this.indice,
    required this.palabras,
    required this.ancho,
    required this.principal,
    required this.compacto,
    required this.jugando,
    required this.terminada,
    required this.destapadas,
    required this.ciclo,
    required this.ola,
    required this.mostrarFalladas,
  });

  final int indice;
  final List<List<FichaTermino>> palabras;
  final double ancho;
  final bool principal;
  final bool compacto;
  final bool jugando;
  final bool terminada;
  final Map<String, int> destapadas;
  final int ciclo;
  final bool ola;
  final bool mostrarFalladas;

  @override
  Widget build(BuildContext context) {
    // Resuelto solo se pinta con la partida ya cerrada: mientras se voltea el intento que lo
    // resuelve, sus letras se destapan como las demás y la ola llega después.
    final completo = !jugando && _completo(palabras);
    final largo = palabras.fold<int>(1, (m, p) => math.max(m, p.length));
    final hueco = principal ? 6.0 : 4.0;
    // Del tamaño que quepa la palabra más larga, sin pasar de un tope (un término corto no se
    // agiganta). Si ni al mínimo cabe, la palabra se encoge entera antes que partirse.
    final lado = ((ancho - hueco * (largo - 1)) / largo).clamp(16.0, principal ? (compacto ? 40.0 : 46.0) : (compacto ? 26.0 : 30.0));
    final texto = [for (final p in palabras) p.map((f) => f.caracter ?? '_').join()].join(' ');
    return Semantics(
      label: principal ? 'Término: $texto' : 'Sinónimo: $texto',
      child: ExcludeSemantics(
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: lado * 0.55,
          runSpacing: hueco + 6,
          children: [
            for (final p in palabras)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var k = 0; k < p.length; k++) ...[
                      if (k > 0) SizedBox(width: hueco),
                      _Ficha(
                        ficha: p[k],
                        lado: lado,
                        retraso: destapadas['$indice:${p[k].indice}'],
                        ciclo: ciclo,
                        completo: completo,
                        ola: ola && completo,
                        terminada: terminada,
                        aparecer: mostrarFalladas,
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum _AspectoFicha { oculta, destapada, completa, fallada }

class _Ficha extends StatelessWidget {
  const _Ficha({
    required this.ficha,
    required this.lado,
    required this.retraso,
    required this.ciclo,
    required this.completo,
    required this.ola,
    required this.terminada,
    required this.aparecer,
  });

  final FichaTermino ficha;
  final double lado;
  final int? retraso;
  final int ciclo;
  final bool completo;
  final bool ola;
  final bool terminada;
  final bool aparecer;

  _AspectoFicha get _aspecto {
    if (!ficha.descubierta) return ficha.caracter != null && terminada ? _AspectoFicha.fallada : _AspectoFicha.oculta;
    return completo ? _AspectoFicha.completa : _AspectoFicha.destapada;
  }

  @override
  Widget build(BuildContext context) {
    final f = ficha;
    if (!f.esLetra) {
      // Guiones, números, puntos: tal cual, sin casilla.
      return SizedBox(
        width: lado * 0.5,
        height: lado * 1.14,
        child: Center(
          child: Text(f.caracter ?? '', style: TextStyle(color: kTintaSeda, fontSize: lado * 0.5, fontWeight: FontWeight.w600)),
        ),
      );
    }
    final aspecto = _aspecto;
    final quieto = MediaQuery.disableAnimationsOf(context);

    // Recién resuelto: la ola coral recorre el término (cuando llega, el destape ya ha acabado).
    if (ola && aspecto == _AspectoFicha.completa && !quieto) {
      final o = f.indice * 55;
      final total = o + 520;
      return TweenAnimationBuilder<double>(
        key: const ValueKey('ola'),
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: total),
        builder: (context, v, _) {
          final t = ((v * total - o) / 520).clamp(0.0, 1.0);
          return Transform.translate(
            offset: Offset(0, -lado * 0.2 * math.sin(math.pi * t)),
            child: Stack(children: [
              _cara(_AspectoFicha.destapada),
              Opacity(opacity: Curves.easeOut.transform(t), child: _cara(_AspectoFicha.completa)),
            ]),
          );
        },
      );
    }

    // Recién destapada: sale del hueco con un muelle y un destello coral.
    final r = retraso;
    if (r != null && !quieto && aspecto != _AspectoFicha.oculta) {
      final total = r + 620;
      return TweenAnimationBuilder<double>(
        key: ValueKey('destapa-$ciclo'),
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: total),
        builder: (context, v, _) {
          final t = ((v * total - r) / 620).clamp(0.0, 1.0);
          if (t <= 0) return _cara(_AspectoFicha.oculta);
          return _cara(aspecto, escala: 0.55 + 0.45 * _muelle.transform(t), destello: 1 - t);
        },
      );
    }

    // Recién terminada: lo que faltaba aparece, despacio.
    if (aparecer && aspecto == _AspectoFicha.fallada && !quieto) {
      final a = f.indice * 70;
      final total = a + 420;
      return TweenAnimationBuilder<double>(
        key: const ValueKey('fallada'),
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: total),
        builder: (context, v, _) {
          final t = ((v * total - a) / 420).clamp(0.0, 1.0);
          return _cara(_AspectoFicha.fallada, opacidadLetra: Curves.easeOut.transform(t));
        },
      );
    }
    return _cara(aspecto);
  }

  Widget _cara(_AspectoFicha a, {double escala = 1, double destello = 0, double opacidadLetra = 1}) {
    final radio = BorderRadius.circular(lado * 0.26);
    final (Color? fondo, Gradient? degradado, Color letra) = switch (a) {
      _AspectoFicha.oculta || _AspectoFicha.fallada => (kHuecoMedGuess, null, kGrisClaroSeda),
      _AspectoFicha.destapada => (kSuperficieSeda, null, kTintaSeda),
      _AspectoFicha.completa => (null, kDegradadoCoral, Colors.white),
    };
    final mostrarLetra = a != _AspectoFicha.oculta;
    return Transform.scale(
      scale: escala,
      child: Container(
        width: lado,
        height: lado * 1.14,
        decoration: BoxDecoration(
          color: fondo,
          gradient: degradado,
          borderRadius: radio,
          boxShadow: [
            if (destello > 0) BoxShadow(color: kAcentoSeda.withValues(alpha: 0.6 * destello), blurRadius: 18, spreadRadius: 2),
            if (a == _AspectoFicha.destapada) ...sombraSeda(0.9),
            if (a == _AspectoFicha.completa)
              BoxShadow(color: kAcentoOscuroSeda.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: Stack(alignment: Alignment.center, children: [
          if (mostrarLetra)
            Opacity(
              opacity: opacidadLetra,
              child: Text(
                ficha.caracter ?? '',
                style: TextStyle(color: letra, fontSize: lado * 0.5, fontWeight: FontWeight.w600, height: 1),
              ),
            ),
          // La raya coral de una letra destapada: la marca de «esto ya lo tienes».
          if (a == _AspectoFicha.destapada)
            Positioned(
              bottom: lado * 0.12,
              child: Container(
                width: lado * 0.36,
                height: math.max(2.0, lado * 0.065),
                decoration: BoxDecoration(color: kAcentoSeda, borderRadius: BorderRadius.circular(9)),
              ),
            ),
        ]),
      ),
    );
  }
}

/* ════════════════════════════════════════════════════════════════════════
   Los seis intentos
═══════════════════════════════════════════════════════════════════════════ */

/// Los seis intentos del día en dos filas de tres: los usados, con su palabra y sus colores; los
/// libres, vacíos. Así se ve a la vez cuántos quedan y qué se ha probado.
class IntentosSeda extends StatelessWidget {
  const IntentosSeda({super.key, required this.intentos, this.alto = 36});

  final List<IntentoMedGuess> intentos;
  final double alto;

  @override
  Widget build(BuildContext context) {
    Widget fila(int desde) => Row(
          children: [
            for (var k = 0; k < 3; k++) ...[
              if (k > 0) const SizedBox(width: 8),
              Expanded(
                child: HuecoIntentoSeda(
                  alto: alto,
                  numero: desde + k + 1,
                  intento: desde + k < intentos.length ? intentos[desde + k] : null,
                ),
              ),
            ],
          ],
        );
    return Column(children: [fila(0), SizedBox(height: alto < 36 ? 6 : 8), fila(3)]);
  }
}

class HuecoIntentoSeda extends StatelessWidget {
  const HuecoIntentoSeda({super.key, required this.numero, required this.intento, this.alto = 36});

  final int numero;
  final double alto;
  final IntentoMedGuess? intento;

  @override
  Widget build(BuildContext context) {
    final i = intento;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 380),
      switchInCurve: kCurvaSeda,
      transitionBuilder: (hijo, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween<double>(begin: 0.82, end: 1).animate(a), child: hijo),
      ),
      child: i == null
          ? Container(
              key: ValueKey('vacio-$numero'),
              height: alto,
              decoration: BoxDecoration(color: kHuecoMedGuess.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(12)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var k = 0; k < largoIntentoMedGuess; k++) ...[
                    if (k > 0) const SizedBox(width: 6),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(color: _bordeVacio, shape: BoxShape.circle),
                    ),
                  ],
                ],
              ),
            )
          : Semantics(
              key: ValueKey('intento-$numero-${i.palabra}'),
              label: 'Intento $numero: ${i.palabra}',
              child: ExcludeSemantics(
                child: Container(
                  height: alto,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    color: kSuperficieSeda,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: sombraSeda(0.6),
                  ),
                  child: Row(
                    children: [
                      for (var k = 0; k < largoIntentoMedGuess; k++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 1.2),
                            child: _LetraMini(letra: i.palabra[k], estado: i.resultado[k], alto: alto - 12),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _LetraMini extends StatelessWidget {
  const _LetraMini({required this.letra, required this.estado, required this.alto});

  final String letra;
  final LetraMedGuess estado;
  final double alto;

  @override
  Widget build(BuildContext context) {
    final (Color fondo, Color texto) = switch (estado) {
      LetraMedGuess.encontrada => (kAcentoSeda, Colors.white),
      LetraMedGuess.conocida => (kAcentoSuaveSeda, kAcentoProfundoSeda),
      LetraMedGuess.ausente => (Colors.transparent, kGrisClaroSeda),
    };
    return Container(
      height: alto,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(6)),
      child: Text(letra, style: TextStyle(color: texto, fontSize: 12.5, fontWeight: FontWeight.w600, height: 1)),
    );
  }
}

/* ════════════════════════════════════════════════════════════════════════
   La fila donde se escribe
═══════════════════════════════════════════════════════════════════════════ */

/// Las cinco casillas del intento, encima del teclado. Al enviar, se voltean una tras otra con su
/// color (y a la vez se encienden en el término las letras que destapan); una palabra rechazada
/// hace temblar la fila.
class EntradaSeda extends StatelessWidget {
  const EntradaSeda({
    super.key,
    required this.letras,
    required this.revelando,
    required this.ciclo,
    required this.sacudidas,
    required this.enviando,
    this.lado = 52,
  });

  final String letras;

  /// El intento que se está volteando (o null si se escribe).
  final IntentoMedGuess? revelando;
  final int ciclo;
  final int sacudidas;
  final bool enviando;
  final double lado;

  @override
  Widget build(BuildContext context) {
    final r = revelando;
    final palabra = r?.palabra ?? letras;
    Widget fila = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < largoIntentoMedGuess; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          _CasillaEntrada(
            key: ValueKey('entrada-$i-${r != null ? ciclo : 0}'),
            lado: lado,
            letra: i < palabra.length ? palabra[i] : '',
            estado: r?.resultado[i],
            orden: i,
            cursor: r == null && !enviando && i == letras.length,
            enviando: enviando,
          ),
        ],
      ],
    );
    fila = TweenAnimationBuilder<double>(
      key: ValueKey('sacudida-$sacudidas'),
      tween: Tween(begin: sacudidas == 0 ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 420),
      builder: (_, t, child) => Transform.translate(offset: Offset(math.sin(t * math.pi * 6) * 9 * (1 - t), 0), child: child),
      child: fila,
    );
    return Semantics(
      label: r != null ? 'Intento enviado: ${r.palabra}' : 'Tu intento: ${letras.isEmpty ? 'vacío' : letras}',
      child: ExcludeSemantics(child: fila),
    );
  }
}

class _CasillaEntrada extends StatelessWidget {
  const _CasillaEntrada({
    super.key,
    required this.lado,
    required this.letra,
    required this.estado,
    required this.orden,
    required this.cursor,
    required this.enviando,
  });

  final double lado;
  final String letra;
  final LetraMedGuess? estado;
  final int orden;
  final bool cursor;
  final bool enviando;

  @override
  Widget build(BuildContext context) {
    final e = estado;
    if (e != null && !MediaQuery.disableAnimationsOf(context)) {
      // Se voltea sobre su eje horizontal: a mitad de giro cambia de color.
      final inicio = orden * msEntreCasillasMedGuess / msReveladoMedGuess;
      final fin = (orden * msEntreCasillasMedGuess + msVolteoMedGuess) / msReveladoMedGuess;
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: msReveladoMedGuess),
        curve: Interval(inicio, fin, curve: Curves.easeInOut),
        builder: (_, t, __) => Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(1, math.cos(t * math.pi).abs().clamp(0.02, 1.0), 1),
          child: _cara(t < 0.5 ? null : e),
        ),
      );
    }
    if (letra.isNotEmpty && e == null) {
      // La letra recién tecleada entra con un pequeño salto.
      return TweenAnimationBuilder<double>(
        key: ValueKey('letra-$letra'),
        tween: Tween(begin: 1.14, end: 1),
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        builder: (_, s, child) => Transform.scale(scale: s, child: child),
        child: _cara(null),
      );
    }
    return _cara(e);
  }

  Widget _cara(LetraMedGuess? e) {
    final conLetra = letra.isNotEmpty;
    final (Color? fondo, Gradient? degradado, Color texto, Color? borde) = switch (e) {
      LetraMedGuess.encontrada => (null, kDegradadoCoral, Colors.white, null),
      LetraMedGuess.conocida => (kAcentoSuaveSeda, null, kAcentoProfundoSeda, null),
      LetraMedGuess.ausente => (_ausente, null, kGrisSeda, null),
      null when conLetra => (kSuperficieSeda, null, kTintaSeda, const Color(0xFFCFC4BE)),
      null => (kSuperficieSeda, null, kTintaSeda, cursor ? kAcentoSeda : _bordeVacio),
    };
    return AnimatedOpacity(
      opacity: enviando ? 0.55 : 1,
      duration: const Duration(milliseconds: 250),
      child: Container(
        width: lado,
        height: lado,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fondo,
          gradient: degradado,
          borderRadius: BorderRadius.circular(lado * 0.28),
          border: borde == null ? null : Border.all(color: borde, width: cursor && !conLetra ? 2 : 1.4),
          boxShadow: conLetra && e == null ? sombraSeda(0.7) : null,
        ),
        child: Text(
          letra,
          style: TextStyle(color: texto, fontSize: lado * 0.44, fontWeight: FontWeight.w600, height: 1),
        ),
      ),
    );
  }
}

/* ════════════════════════════════════════════════════════════════════════
   Teclado
═══════════════════════════════════════════════════════════════════════════ */

enum _AspectoTecla { normal, esta, noEsta, principal, apagada }

/// El teclado propio (el del sistema taparía media pantalla y no sabe colores): QWERTY, «Enviar» a
/// la izquierda de la última fila y borrar a la derecha. Cada letra dice lo que se sabe de ella.
class TecladoSeda extends StatelessWidget {
  const TecladoSeda({
    super.key,
    required this.estados,
    required this.activo,
    required this.puedeEnviar,
    required this.enviando,
    required this.onLetra,
    required this.onBorrar,
    required this.onEnviar,
    this.alto = 48,
  });

  final Map<String, LetraMedGuess> estados;
  final bool activo;
  final bool puedeEnviar;
  final bool enviando;
  final ValueChanged<String> onLetra;
  final VoidCallback onBorrar;
  final VoidCallback onEnviar;
  final double alto;

  static const _filas = ['QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM'];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var f = 0; f < _filas.length; f++) ...[
          if (f > 0) const SizedBox(height: 7),
          Row(
            children: [
              if (f == 1) const Spacer(),
              if (f == 2)
                _Tecla(
                  flex: 3,
                  alto: alto,
                  etiqueta: 'Enviar',
                  semantica: 'Enviar intento',
                  aspecto: puedeEnviar || enviando ? _AspectoTecla.principal : _AspectoTecla.apagada,
                  cargando: enviando,
                  onTap: puedeEnviar ? onEnviar : null,
                ),
              for (final l in _filas[f].split(''))
                _Tecla(
                  flex: 2,
                  alto: alto,
                  etiqueta: l,
                  semantica: l,
                  aspecto: switch (estados[l]) {
                    LetraMedGuess.encontrada || LetraMedGuess.conocida => _AspectoTecla.esta,
                    LetraMedGuess.ausente => _AspectoTecla.noEsta,
                    null => _AspectoTecla.normal,
                  },
                  onTap: activo ? () => onLetra(l) : null,
                ),
              if (f == 1) const Spacer(),
              if (f == 2)
                _Tecla(
                  flex: 3,
                  alto: alto,
                  icono: Icons.backspace_outlined,
                  semantica: 'Borrar',
                  aspecto: _AspectoTecla.normal,
                  onTap: activo ? onBorrar : null,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Tecla extends StatefulWidget {
  const _Tecla({
    required this.flex,
    required this.alto,
    required this.semantica,
    required this.aspecto,
    this.etiqueta,
    this.icono,
    this.cargando = false,
    this.onTap,
  });

  final int flex;
  final double alto;
  final String? etiqueta;
  final IconData? icono;
  final String semantica;
  final _AspectoTecla aspecto;
  final bool cargando;
  final VoidCallback? onTap;

  @override
  State<_Tecla> createState() => _TeclaState();
}

class _TeclaState extends State<_Tecla> {
  bool _abajo = false;

  @override
  Widget build(BuildContext context) {
    final activa = widget.onTap != null;
    final (Color? fondo, Gradient? degradado, Color texto, bool sombra) = switch (widget.aspecto) {
      _AspectoTecla.normal => (kSuperficieSeda, null, kTintaSeda, true),
      _AspectoTecla.esta => (kAcentoSeda, null, Colors.white, true),
      _AspectoTecla.noEsta => (Colors.transparent, null, kGrisClaroSeda, false),
      _AspectoTecla.principal => (null, kDegradadoCoral, Colors.white, true),
      _AspectoTecla.apagada => (kSuperficieSeda.withValues(alpha: 0.6), null, kGrisClaroSeda, false),
    };
    return Expanded(
      flex: widget.flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2.5),
        child: Semantics(
          button: true,
          enabled: activa,
          label: widget.semantica,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // En un teclado el toque cuenta al bajar el dedo: es lo que se espera de una tecla.
            onTapDown: activa
                ? (_) {
                    setState(() => _abajo = true);
                    widget.onTap!();
                  }
                : null,
            onTapUp: (_) => setState(() => _abajo = false),
            onTapCancel: () => setState(() => _abajo = false),
            child: AnimatedScale(
              scale: _abajo ? 0.9 : 1,
              duration: Duration(milliseconds: _abajo ? 60 : 160),
              curve: _abajo ? Curves.easeOut : Curves.easeOutBack,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                height: widget.alto,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _abajo && fondo == kSuperficieSeda ? const Color(0xFFF1E9E5) : fondo,
                  gradient: degradado,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: sombra && !_abajo
                      ? [
                          BoxShadow(
                            color: const Color(0xFF5A3027).withValues(alpha: 0.09),
                            blurRadius: 2,
                            offset: const Offset(0, 1.5),
                          ),
                        ]
                      : null,
                ),
                child: ExcludeSemantics(
                  child: widget.cargando
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : widget.icono != null
                          ? Icon(widget.icono, size: 21, color: texto)
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: Text(
                                  widget.etiqueta!,
                                  style: TextStyle(
                                    color: texto,
                                    fontSize: widget.etiqueta!.length > 1 ? 13.5 : 17,
                                    fontWeight: widget.aspecto == _AspectoTecla.normal ? FontWeight.w500 : FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/* ════════════════════════════════════════════════════════════════════════
   La pista
═══════════════════════════════════════════════════════════════════════════ */

/// La pista abierta (la última, salvo que se elija otra) y cuántas quedan por abrir. Antes del
/// primer intento, en su sitio, cómo se juega en una frase.
class PistaSeda extends StatelessWidget {
  const PistaSeda({
    super.key,
    required this.estado,
    required this.indice,
    required this.onCambiar,
    required this.ayuda,
    this.nueva = false,
  });

  final EstadoMedGuess estado;

  /// La pista que se ve.
  final int indice;
  final ValueChanged<int> onCambiar;

  /// Sin intentos todavía: cómo se juega, en lugar de la pista.
  final bool ayuda;

  /// La que se ve se acaba de abrir.
  final bool nueva;

  @override
  Widget build(BuildContext context) {
    final pistas = estado.pistas;
    final total = math.max(estado.totalPistas, pistas.length);
    final Widget contenido;
    if (ayuda) {
      contenido = const _Cuerpo(
        key: ValueKey('ayuda'),
        icono: Icons.touch_app_rounded,
        titulo: 'Cómo se juega',
        texto: 'Escribe cualquier palabra de 5 letras. Las que estén en el término se destapan. '
            'Cada fallo abre una pista.',
      );
    } else if (pistas.isEmpty) {
      if (total == 0) return const SizedBox.shrink();
      contenido = const _Cuerpo(
        key: ValueKey('sin-pistas'),
        icono: Icons.lock_outline_rounded,
        titulo: 'Pistas',
        texto: 'La primera se abre si este intento no lo resuelve.',
      );
    } else {
      final i = indice.clamp(0, pistas.length - 1);
      contenido = GestureDetector(
        key: const ValueKey('pistas'),
        behavior: HitTestBehavior.opaque,
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -150 && i < pistas.length - 1) onCambiar(i + 1);
          if (v > 150 && i > 0) onCambiar(i - 1);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.lightbulb_rounded, size: 17, color: kAcentoOscuroSeda),
                const SizedBox(width: 6),
                Text(
                  'Pista ${i + 1} de $total',
                  style: const TextStyle(color: kGrisSeda, fontSize: 12.5, fontWeight: FontWeight.w500),
                ),
                if (nueva && i == pistas.length - 1) ...[
                  const SizedBox(width: 8),
                  const _Nueva(),
                ],
                const Spacer(),
                for (var k = 0; k < total; k++)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: k < pistas.length ? () => onCambiar(k) : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: k == i ? 16 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: k == i
                              ? kAcentoOscuroSeda
                              : k < pistas.length
                                  ? kAcentoSeda.withValues(alpha: 0.45)
                                  : kLineaSeda,
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              transitionBuilder: (hijo, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween<Offset>(begin: const Offset(0.04, 0), end: Offset.zero).animate(a),
                  child: hijo,
                ),
              ),
              layoutBuilder: (actual, previos) =>
                  Stack(alignment: Alignment.topLeft, children: [...previos, ?actual]),
              child: SizedBox(
                key: ValueKey('pista-$i'),
                width: double.infinity,
                child: Text(
                  pistas[i],
                  style: const TextStyle(color: kTintaSeda, fontSize: 15, height: 1.4),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: kCurvaSeda,
      alignment: Alignment.topCenter,
      child: TweenAnimationBuilder<double>(
        // Una pista nueva: la tarjeta da un latido coral.
        key: ValueKey('latido-${nueva ? pistas.length : 0}'),
        tween: Tween(begin: nueva ? 0 : 1, end: 1),
        duration: const Duration(milliseconds: 900),
        builder: (context, v, child) => Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: BoxDecoration(
            color: kSuperficieSeda,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              ...sombraSeda(0.8),
              if (v < 1) BoxShadow(color: kAcentoSeda.withValues(alpha: 0.45 * math.sin(math.pi * v)), blurRadius: 22, spreadRadius: 1),
            ],
          ),
          child: child,
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topLeft, children: [...previos, ?actual]),
          child: contenido,
        ),
      ),
    );
  }
}

class _Cuerpo extends StatelessWidget {
  const _Cuerpo({super.key, required this.icono, required this.titulo, required this.texto});

  final IconData icono;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(color: kAcentoSuaveSeda, shape: BoxShape.circle),
            child: Icon(icono, size: 17, color: kAcentoProfundoSeda),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: const TextStyle(color: kTintaSeda, fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text(texto, style: const TextStyle(color: kGrisSeda, fontSize: 13.5, height: 1.4)),
              ],
            ),
          ),
        ],
      );
}

class _Nueva extends StatelessWidget {
  const _Nueva();

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.4, end: 1),
        duration: const Duration(milliseconds: 520),
        curve: Curves.elasticOut,
        builder: (context, v, child) => Transform.scale(scale: v, child: child),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(color: kAcentoSuaveSeda, borderRadius: BorderRadius.circular(99)),
          child: const Text(
            'Nueva',
            style: TextStyle(color: kAcentoProfundoSeda, fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      );
}
