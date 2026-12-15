// La música propia de la variante D · Seda: qué temas encuentra en sus carpetas, que la carga no se
// repita, que su disco del tocadiscos vaya delante y suene de fábrica (barajado en cada vuelta y sin
// repetir seguido), y que fuera de la D suene lo de siempre, elija lo que elija la D.
//
// No se prueba que suene (eso necesita un dispositivo): se prueban las decisiones.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mirdaily_app/core/audio/background_music.dart';
import 'package:mirdaily_app/core/providers/settings_provider.dart';
import 'package:mirdaily_app/features/musica/catalogo_musica.dart';
import 'package:mirdaily_app/features/splash/intro_music.dart';
import 'package:mirdaily_app/variantes/comun/variante.dart';
import 'package:mirdaily_app/variantes/d_seda/musica_seda.dart';

const _fondo = ['audio/seda/fondo/Alba.mp3', 'audio/seda/fondo/Brisa.mp3', 'audio/seda/fondo/Calma.mp3'];
const _titulos = {'Alba', 'Brisa', 'Calma'};

MusicaSeda _seda(Variante v, {List<String> carga = const ['audio/seda/carga/entrada.mp3'], List<String> fondo = _fondo}) =>
    MusicaSeda(VarianteActual(v), carga: carga, fondo: fondo);

/// La música de fondo enganchada a la estantería de [m], sin reproductor.
///
/// [esperar] deja que los ajustes se lean de disco: fuera de un `testWidgets` basta con una vuelta
/// del bucle; dentro, el reloj es de mentira y hay que bombear (`tester.pump`).
Future<(SettingsProvider, BackgroundMusic)> _enganchar(
  MusicaSeda m, {
  int semilla = 1,
  Future<void> Function()? esperar,
}) async {
  final ajustes = SettingsProvider();
  await (esperar?.call() ?? Future<void>.delayed(Duration.zero));
  final musica = BackgroundMusic(ajustes, audio: false, catalogo: m.catalogo, azar: math.Random(semilla));
  await musica.start();
  return (ajustes, musica);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('las carpetas', () {
    test('coge solo el audio de la carpeta, por orden alfabético y relativo a assets/', () {
      final temas = MusicaSeda.temasEn([
        'assets/audio/seda/fondo/b%20segundo.mp3',
        'assets/audio/seda/fondo/A%20primero.MP3',
        'assets/audio/seda/fondo/.gitkeep',
        'assets/audio/seda/fondo/notas.txt',
        'assets/audio/seda/fondo/viejos/c.mp3',
        'assets/audio/seda/carga/entrada.mp3',
        'assets/audio/main.mp3',
      ], MusicaSeda.carpetaFondo);
      expect(temas, ['audio/seda/fondo/A primero.MP3', 'audio/seda/fondo/b segundo.mp3']);
    });

    test('los nombres con tildes se decodifican', () {
      final temas = MusicaSeda.temasEn(['assets/audio/seda/carga/Ma%C3%B1ana.m4a'], MusicaSeda.carpetaCarga);
      expect(temas, ['audio/seda/carga/Mañana.m4a']);
    });

    test('el nombre del tema sale del fichero', () {
      expect(MusicaSeda.tituloDe('audio/seda/fondo/Warm Hiss and Bloom.mp3'), 'Warm Hiss and Bloom');
      expect(MusicaSeda.tituloDe('audio/seda/fondo/tema_nuevo.m4a'), 'tema nuevo');
    });
  });

  group('en la D', () {
    test('la carga suena una vez, sin repetir', () {
      final t = _seda(Variante.d).temaDeCarga();
      expect(t?.asset, 'audio/seda/carga/entrada.mp3');
      expect(t?.repetir, isFalse);
    });

    test('el disco de Seda va delante, suena de fábrica y detrás están los de siempre', () {
      final c = _seda(Variante.d).catalogo.value;
      expect(c.albumes.first.id, MusicaSeda.idDisco);
      expect(c.porId(null).id, MusicaSeda.idDisco, reason: 'sin elegir, el de Seda');
      expect(c.albumes.skip(1).map((a) => a.id), kCatalogoMusica.map((a) => a.id));
      final disco = c.albumes.first;
      expect(disco.pistas.map((p) => p.titulo).toSet(), _titulos);
      expect(disco.vieneDeSerie, isTrue, reason: 'va en la APK: no descarga nada');
      expect(disco.barajar, isTrue);
      expect(disco.pausaEntrePistas, MusicaSeda.silencioEntreTemas);
    });

    test('con la carpeta de fondo vacía, sin disco propio y la de siempre de fábrica', () {
      final m = _seda(Variante.d, carga: const [], fondo: const []);
      expect(m.temaDeCarga(), isNull);
      expect(m.disco, isNull);
      expect(m.catalogo.value.porId(null).id, kAlbumPorDefecto);
      expect(m.catalogo.value.albumes.map((a) => a.id), kCatalogoMusica.map((a) => a.id));
    });
  });

  group('fuera de la D', () {
    for (final v in [Variante.a, Variante.b, Variante.c]) {
      test('${v.nombre} no la oye y no tiene más disco que el de siempre', () {
        final m = _seda(v);
        expect(m.temaDeCarga(), isNull);
        expect(m.catalogo.value.albumes.map((a) => a.id), [kAlbumPorDefecto]);
        expect(m.catalogo.value.porId('ruido').id, kAlbumPorDefecto, reason: 'lo elegido en la D no cuenta');
      });
    }

    test('en «todas», cambiar de variante cambia la estantería al momento', () async {
      final variante = VarianteActual(Variante.d);
      final m = MusicaSeda(variante, carga: const [], fondo: _fondo);
      var avisos = 0;
      m.catalogo.addListener(() => avisos++);

      await variante.cambiar(Variante.a);
      expect(m.catalogo.value.albumes.map((a) => a.id), [kAlbumPorDefecto]);
      await variante.cambiar(Variante.d);
      expect(m.catalogo.value.albumes.first.id, MusicaSeda.idDisco);
      expect(avisos, 2);
    });
  });

  group('enganchada a los reproductores', () {
    testWidgets('el disco suena entero en cada vuelta, barajado y sin repetir seguido', (tester) async {
      final (_, musica) = await _enganchar(_seda(Variante.d), esperar: tester.pump);
      expect(musica.album.id, MusicaSeda.idDisco);
      final sonadas = [musica.pistaSonando!.titulo];
      for (var i = 0; i < 29; i++) {
        musica.simularFinDePista();
        // Entre tema y tema, el silencio de siempre (45 s); al acabar el disco, el descanso largo.
        expect(musica.enDescanso, isTrue);
        await tester.pump(const Duration(seconds: 61));
        sonadas.add(musica.pistaSonando!.titulo);
      }
      for (var r = 0; r < 10; r++) {
        expect(sonadas.sublist(r * 3, r * 3 + 3).toSet(), _titulos, reason: 'vuelta $r: cada tema una vez');
      }
      for (var i = 1; i < sonadas.length; i++) {
        expect(sonadas[i], isNot(sonadas[i - 1]), reason: 'nunca el mismo dos veces seguidas');
      }
      final vueltas = {for (var r = 0; r < 10; r++) sonadas.sublist(r * 3, r * 3 + 3).join(',')};
      expect(vueltas.length, greaterThan(1), reason: 'cada vuelta se baraja de nuevo');
      musica.dispose();
    });

    testWidgets('entre tema y tema calla 45 s', (tester) async {
      final (_, musica) = await _enganchar(_seda(Variante.d), esperar: tester.pump);
      final primera = musica.pistaSonando!.titulo;
      musica.simularFinDePista();
      await tester.pump(const Duration(seconds: 44));
      expect(musica.enDescanso, isTrue);
      expect(musica.numeroSonando, 1);
      await tester.pump(const Duration(seconds: 2));
      expect(musica.enDescanso, isFalse);
      expect(musica.numeroSonando, 2);
      expect(musica.pistaSonando!.titulo, isNot(primera));
      musica.dispose();
    });

    test('cada entrada en la app empieza por un tema distinto', () async {
      final primeras = <String>{};
      for (var semilla = 0; semilla < 40; semilla++) {
        final (_, musica) = await _enganchar(_seda(Variante.d, carga: const []), semilla: semilla);
        primeras.add(musica.pistaSonando!.titulo);
        musica.dispose();
      }
      expect(primeras, _titulos, reason: 'no empieza siempre por la misma');
    });

    test('con un solo tema no se atasca', () async {
      final (_, musica) = await _enganchar(_seda(Variante.d, fondo: const ['audio/seda/fondo/Solo.mp3']));
      expect(musica.pistaSonando!.titulo, 'Solo');
      expect(musica.orden, [0]);
      musica.dispose();
    });

    test('lo elegido en la D solo suena con la D', () async {
      final variante = VarianteActual(Variante.a);
      final m = MusicaSeda(variante, carga: const [], fondo: _fondo);
      final (ajustes, musica) = await _enganchar(m);
      expect(musica.album.id, kAlbumPorDefecto, reason: 'en la A, la de siempre');

      await variante.cambiar(Variante.d);
      expect(musica.album.id, MusicaSeda.idDisco, reason: 'al pasar a la D, su disco, sin esperar');
      await ajustes.setMusicAlbum('ruido');
      expect(musica.albumSonando.id, 'ruido');

      final antes = musica.reproduccionesIniciadas;
      await variante.cambiar(Variante.a);
      expect(musica.album.id, kAlbumPorDefecto, reason: 'el ruido no sale de la D');
      expect(musica.reproduccionesIniciadas, antes + 1, reason: 'cambia de disco al momento');
      musica.dispose();
    });

    test('sin catálogo, BackgroundMusic suena con main.mp3 como siempre', () async {
      final ajustes = SettingsProvider();
      await Future<void>.delayed(Duration.zero);
      final musica = BackgroundMusic(ajustes, audio: false);
      await musica.start();
      expect(musica.pistaSonando?.recurso, 'audio/main.mp3');
      musica.dispose();
    });

    test('IntroMusic usa el tema de la D, y sin él la intro en bucle de siempre', () async {
      final ajustes = SettingsProvider();
      await Future<void>.delayed(Duration.zero);

      final deSeda = IntroMusic(ajustes, tema: _seda(Variante.d).temaDeCarga);
      await deSeda.start();
      expect(deSeda.temaActual, (asset: 'audio/seda/carga/entrada.mp3', repetir: false));
      await deSeda.dispose();

      final deSiempre = IntroMusic(ajustes, tema: _seda(Variante.a).temaDeCarga);
      await deSiempre.start();
      expect(deSiempre.temaActual, (asset: 'audio/intro.mp3', repetir: true));
      await deSiempre.dispose();
    });
  });
}
