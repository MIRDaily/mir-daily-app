// Perfil > Música: catálogo, ruido generado, descargas con caché, álbumes en
// la música de fondo, el motor 3D del tocadiscos y la pantalla.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mirdaily_app/core/audio/background_music.dart';
import 'package:mirdaily_app/core/providers/settings_provider.dart';
import 'package:mirdaily_app/features/musica/almacen_musica.dart';
import 'package:mirdaily_app/features/musica/catalogo_musica.dart';
import 'package:mirdaily_app/features/musica/musica_screen.dart';
import 'package:mirdaily_app/features/musica/ruido.dart';
import 'package:mirdaily_app/features/musica/tocadiscos/escena_tocadiscos.dart';
import 'package:mirdaily_app/features/musica/tocadiscos/mallas.dart';
import 'package:mirdaily_app/features/musica/tocadiscos/motor3d.dart';

const _remoto = AlbumMusica(
  id: 'prueba',
  titulo: 'Prueba',
  vibe: 'Para los tests',
  arte: ArtePortada.ondas,
  paleta: PaletaPortada(Colors.black, Colors.white, Colors.red, Colors.white),
  pistas: [
    PistaMusica.remota('Uno', 'prueba/01.m4a', bytes: 3000),
    PistaMusica.remota('Dos', 'prueba/02.m4a', bytes: 2000),
  ],
);

Future<Directory> _temporal() => Directory.systemTemp.createTemp('musica_test');

/// Servidor de mentira: sirve [bytes] bytes por fichero, en trozos de 500.
MockClient _servidor({Map<String, int>? tamanos, int estado = 200, List<String>? pedidos}) =>
    MockClient.streaming((req, _) async {
      pedidos?.add(req.url.path);
      final nombre = req.url.path.split('/musica/').last;
      final n = tamanos?[nombre] ?? 0;
      final trozos = [for (var i = 0; i < n; i += 500) Uint8List(math.min(500, n - i))];
      return http.StreamedResponse(Stream.fromIterable(trozos), estado, contentLength: n);
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('catálogo', () {
    test('ids únicos y la de siempre viene en la APK', () {
      final ids = kCatalogoMusica.map((a) => a.id).toSet();
      expect(ids.length, kCatalogoMusica.length);
      expect(albumPorId(kAlbumPorDefecto).vieneDeSerie, isTrue);
      // Toda pista que viaja en la APK tiene que estar de verdad en assets/.
      for (final a in kCatalogoMusica) {
        for (final p in a.pistas.where((p) => p.recurso != null)) {
          expect(File('assets/${p.recurso}').existsSync(), isTrue, reason: p.recurso);
        }
      }
    });

    test('un id que ya no existe vuelve a la de siempre', () {
      expect(albumPorId('borrado').id, kAlbumPorDefecto);
      expect(albumPorId(null).id, kAlbumPorDefecto);
    });

    test('el ruido es un bucle, suena más bajo y no se descarga', () {
      final ruido = albumPorId('ruido');
      expect(ruido.bucle, isTrue);
      expect(ruido.ganancia, lessThan(1));
      expect(ruido.vieneDeSerie, isTrue);
      expect(ruido.bytesRemotos, 0);
    });

    test('los textos caben: género corto en la funda', () {
      for (final a in kCatalogoMusica) {
        expect(a.titulo.length, lessThanOrEqualTo(12), reason: a.titulo);
        expect(a.vibe.length, lessThanOrEqualTo(17), reason: a.vibe);
      }
    });
  });

  group('ruido generado', () {
    for (final tipo in TipoRuido.values) {
      test('${tipo.name}: WAV mono de 20 s que empalma sin salto', () {
        final wav = generarRuidoWav(tipo);
        final b = ByteData.sublistView(wav);
        expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
        expect(b.getUint16(22, Endian.little), 1, reason: 'mono');
        final fs = b.getUint32(24, Endian.little);
        expect(fs, 22050);
        final n = (wav.length - 44) ~/ 2;
        expect(n, fs * 20);

        int muestra(int i) => b.getInt16(44 + i * 2, Endian.little);
        // Paso medio entre muestras seguidas y paso en la costura del bucle.
        var suma = 0.0, rms = 0.0;
        for (var i = 1; i < n; i++) {
          suma += (muestra(i) - muestra(i - 1)).abs();
          rms += muestra(i) * muestra(i).toDouble();
        }
        final pasoMedio = suma / (n - 1);
        final costura = (muestra(0) - muestra(n - 1)).abs();
        expect(costura, lessThan(pasoMedio * 6), reason: 'el bucle no debe chasquear');
        rms = math.sqrt(rms / n) / 32767;
        expect(rms, inInclusiveRange(0.10, 0.22));
      });
    }

    test('es determinista: el mismo color, el mismo fichero', () {
      expect(generarRuidoWav(TipoRuido.rosa), generarRuidoWav(TipoRuido.rosa));
    });
  });

  group('almacén de música', () {
    test('sin pedir nada no toca la red', () async {
      final pedidos = <String>[];
      final dir = await _temporal();
      final almacen = AlmacenMusica(
        cliente: _servidor(pedidos: pedidos),
        directorio: () async => dir,
        baseUrl: 'https://x.test/musica/',
      );
      await almacen.comprobarTodo([...kCatalogoMusica, _remoto]);
      expect(pedidos, isEmpty);
      expect(almacen.estado(_remoto).fase, FaseAlbum.sinDescargar);
      expect(almacen.estado(albumPorId('lofi')).fase, FaseAlbum.proximamente);
      expect(almacen.estado(albumPorId('clasica')).fase, FaseAlbum.lista);
      almacen.dispose();
    });

    test('descarga la primera pista, avisa, y sigue con el resto', () async {
      final dir = await _temporal();
      final pedidos = <String>[];
      final almacen = AlmacenMusica(
        cliente: _servidor(tamanos: {'prueba/01.m4a': 3000, 'prueba/02.m4a': 2000}, pedidos: pedidos),
        directorio: () async => dir,
        baseUrl: 'https://x.test/musica/',
      );
      final fases = <FaseAlbum>[];
      almacen.addListener(() => fases.add(almacen.estado(_remoto).fase));

      final ok = await almacen.descargar(_remoto);
      expect(ok, isTrue);
      expect(await almacen.rutaLocal(_remoto.pistas.first), isNotNull);

      // La segunda baja detrás.
      for (var i = 0; i < 50 && almacen.estado(_remoto).fase != FaseAlbum.lista; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(almacen.estado(_remoto).fase, FaseAlbum.lista);
      expect(pedidos.first, endsWith('prueba/01.m4a'), reason: 'la primera, primero');
      expect(fases, contains(FaseAlbum.descargando));
      expect(await almacen.bytesEnDisco(), 5000);
      // Nada a medias en disco.
      expect(dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.part')), isEmpty);
      almacen.dispose();
    });

    test('una descarga cortada no se da por buena', () async {
      final dir = await _temporal();
      final almacen = AlmacenMusica(
        cliente: _servidor(tamanos: {'prueba/01.m4a': 1200}),
        directorio: () async => dir,
        baseUrl: 'https://x.test/musica/',
      );
      final ok = await almacen.descargar(_remoto);
      expect(ok, isFalse);
      final e = almacen.estado(_remoto);
      expect(e.fase, FaseAlbum.error);
      expect(e.error, contains('cortó'));
      expect(await almacen.rutaLocal(_remoto.pistas.first), isNull);
      expect(await almacen.bytesEnDisco(), 0);
      almacen.dispose();
    });

    test('si el álbum no está en el servidor, lo dice', () async {
      final dir = await _temporal();
      final almacen = AlmacenMusica(
        cliente: _servidor(estado: 404),
        directorio: () async => dir,
        baseUrl: 'https://x.test/musica/',
      );
      expect(await almacen.descargar(_remoto), isFalse);
      expect(almacen.estado(_remoto).error, contains('servidor'));
      almacen.dispose();
    });

    test('borrar lo deja como al principio', () async {
      final dir = await _temporal();
      final almacen = AlmacenMusica(
        cliente: _servidor(tamanos: {'prueba/01.m4a': 3000, 'prueba/02.m4a': 2000}),
        directorio: () async => dir,
        baseUrl: 'https://x.test/musica/',
      );
      await almacen.descargar(_remoto);
      await almacen.borrarDescargas();
      await almacen.comprobar(_remoto);
      expect(almacen.estado(_remoto).fase, FaseAlbum.sinDescargar);
      expect(await almacen.bytesEnDisco(), 0);
      almacen.dispose();
    });

    test('el ruido se genera una vez y se reutiliza', () async {
      final dir = await _temporal();
      final almacen = AlmacenMusica(cliente: _servidor(), directorio: () async => dir);
      final pista = albumPorId('ruido').pistas.first;
      final ruta = await almacen.rutaLocal(pista);
      expect(ruta, isNotNull);
      final antes = File(ruta!).lastModifiedSync();
      expect(await almacen.rutaLocal(pista), ruta);
      expect(File(ruta).lastModifiedSync(), antes);
      almacen.dispose();
    });
  });

  group('la música de fondo con álbumes', () {
    Future<(SettingsProvider, BackgroundMusic)> crear() async {
      final ajustes = SettingsProvider();
      await Future<void>.delayed(Duration.zero);
      final musica = BackgroundMusic(ajustes, audio: false);
      await musica.start();
      return (ajustes, musica);
    }

    test('de fábrica suena la de siempre', () async {
      final (_, musica) = await crear();
      expect(musica.album.id, kAlbumPorDefecto);
      expect(musica.albumSonando.id, kAlbumPorDefecto);
      musica.dispose();
    });

    test('poner otro disco lo arranca una vez, sin esperar el descanso', () async {
      final (ajustes, musica) = await crear();
      final antes = musica.reproduccionesIniciadas;
      await ajustes.setMusicAlbum('ruido');
      expect(musica.album.id, 'ruido');
      expect(musica.albumSonando.id, 'ruido');
      expect(musica.reproduccionesIniciadas, antes + 1);
      musica.dispose();
    });

    test('el ruido suena más bajo con el mismo volumen', () async {
      final (ajustes, musica) = await crear();
      final normal = musica.volumenPara(1);
      await ajustes.setMusicAlbum('ruido');
      expect(musica.volumenPara(1), lessThan(normal));
      musica.dispose();
    });

    test('siguiente pasa de pista y vuelve a la primera al acabar', () async {
      final (ajustes, musica) = await crear();
      await ajustes.setMusicAlbum('ruido');
      final n = musica.album.pistas.length;
      final vistas = <String>{musica.pistaSonando!.titulo};
      for (var i = 0; i < n; i++) {
        musica.siguientePista();
        vistas.add(musica.pistaSonando!.titulo);
      }
      expect(vistas.length, n);
      expect(musica.pistaSonando!.titulo, musica.album.pistas.first.titulo);
      musica.dispose();
    });

    test('cambiar de disco callada no arranca nada hasta volver', () async {
      final (ajustes, musica) = await crear();
      musica.pushSilence();
      final antes = musica.reproduccionesIniciadas;
      await ajustes.setMusicAlbum('ruido');
      expect(musica.reproduccionesIniciadas, antes);
      musica.popSilence();
      expect(musica.reproduccionesIniciadas, antes + 1);
      expect(musica.albumSonando.id, 'ruido');
      musica.dispose();
    });

    test('el disco elegido se recuerda', () async {
      final ajustes = SettingsProvider();
      await Future<void>.delayed(Duration.zero);
      await ajustes.setMusicAlbum('ruido');
      final otra = SettingsProvider();
      await Future<void>.delayed(Duration.zero);
      expect(otra.musicAlbum, 'ruido');
    });
  });

  group('tocadiscos', () {
    test('la aguja cae exactamente en el surco pedido', () {
      for (final r in [G.rFuera, 1.0, G.rDentro]) {
        final f = G.yawPara(r);
        final sx = G.pivX + G.brazoL * math.sin(f) - G.platoX;
        final sz = G.pivZ + G.brazoL * math.cos(f) - G.platoZ;
        expect(math.sqrt(sx * sx + sz * sz), closeTo(r, 0.002));
      }
      expect(G.yawPara(G.rDentro), lessThan(G.yawPara(G.rFuera)), reason: 'hacia dentro gira más');
    });

    test('el brazo se levanta antes de viajar y se posa al llegar', () {
      final e = EstadoTocadiscos(albumPorId(kAlbumPorDefecto))..sonando = true;
      var maxAltoAntesDeMoverse = 0.0;
      for (var i = 0; i < 400; i++) {
        e.avanzar(1 / 60, 0);
        if (e.yaw.abs() < 0.01) maxAltoAntesDeMoverse = math.max(maxAltoAntesDeMoverse, e.alto);
      }
      expect(maxAltoAntesDeMoverse, greaterThan(0.75));
      expect(e.yaw, closeTo(G.yawPara(G.rFuera), 0.03));
      expect(e.alto, lessThan(0.05), reason: 'la aguja en el disco');
      expect(e.omega, closeTo(33.333 * 2 * math.pi / 60, 0.05));

      e.sonando = false;
      var quieto = false;
      for (var i = 0; i < 600 && !quieto; i++) {
        quieto = !e.avanzar(1 / 60, 0);
      }
      expect(quieto, isTrue, reason: 'parado deja de pedir fotogramas');
      expect(e.yaw.abs(), lessThan(0.02));
      expect(e.omega, 0);
    });

    test('cambiar de disco: sale el viejo y cae el nuevo', () {
      final e = EstadoTocadiscos(albumPorId(kAlbumPorDefecto));
      e.ponerDisco(albumPorId('ruido'));
      var subio = 0.0;
      for (var i = 0; i < 240; i++) {
        e.avanzar(1 / 60, 0);
        subio = math.max(subio, e.subida);
      }
      expect(e.disco.id, 'ruido');
      expect(subio, greaterThan(0.5));
      expect(e.subida, 0);
      expect(e.alfa, 1);
    });

    test('el límite de pintado no congela la escena al rearrancar', () {
      final l = LimitadorPintado();
      expect(l.toca(Duration.zero), isTrue);
      expect(l.toca(const Duration(milliseconds: 5)), isFalse);
      expect(l.toca(const Duration(milliseconds: 16)), isTrue);
      expect(l.toca(const Duration(seconds: 40)), isTrue);
      // El Ticker vuelve a empezar desde cero: tiene que pintar.
      expect(l.toca(const Duration(milliseconds: 1)), isTrue);
      expect(l.toca(const Duration(milliseconds: 20)), isTrue);
    });

    test('las caras de las piezas miran hacia fuera', () {
      final m = cilindro(1, 0, 0.3, cx: 2, cz: -1, segmentos: 24, bisel: 0.05);
      for (final c in m.caras) {
        var fx = 0.0, fy = 0.0, fz = 0.0;
        for (final i in c.v) {
          fx += m.p[i * 3];
          fy += m.p[i * 3 + 1];
          fz += m.p[i * 3 + 2];
        }
        fx = fx / c.v.length - 2;
        fy = fy / c.v.length - 0.15;
        fz = fz / c.v.length + 1;
        expect(c.nx * fx + c.ny * fy + c.nz * fz, greaterThan(0));
      }
      // 24 lados + 24 de bisel + tapa + base.
      expect(m.caras.length, 50);
    });

    test('la cámara pone el objetivo en el centro de la imagen', () {
      final cam = Camara()..preparar(const Size(400, 300), bajar: 0);
      final s = [0.0, 0.0];
      final d = cam.proyectar(cam.ox, cam.oy, cam.oz, s);
      expect(s[0], closeTo(200, 0.01));
      expect(s[1], closeTo(150, 0.01));
      expect(d, closeTo(cam.distancia, 0.001));
    });

    test('el modelo se monta con todas sus piezas', () {
      final m = ModeloTocadiscos();
      expect(m.fijas, hasLength(11));
      expect(m.plinto.malla.caras, isNotEmpty);
    });
  });

  group('pantalla', () {
    Future<(SettingsProvider, BackgroundMusic)> montar(WidgetTester tester) async {
      final ajustes = SettingsProvider();
      await tester.pump();
      final musica = BackgroundMusic(ajustes, audio: false);
      await musica.start();
      final dir = await tester.runAsync(_temporal);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: ajustes),
            ChangeNotifierProvider(create: (_) => AlmacenMusica(cliente: _servidor(), directorio: () async => dir!)),
            ChangeNotifierProvider.value(value: musica),
          ],
          child: const MaterialApp(home: MusicaScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      return (ajustes, musica);
    }

    for (final tam in const [Size(360, 640), Size(412, 915), Size(1024, 700)]) {
      testWidgets('se pinta sin desbordes a ${tam.width.toInt()}x${tam.height.toInt()}', (tester) async {
        tester.view.physicalSize = tam;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final (ajustes, _) = await montar(tester);
        expect(find.text('Música'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        await ajustes.setBackgroundMusic(false);
        await tester.pump(const Duration(seconds: 2));
      });
    }

    testWidgets('poner un disco y levantar la aguja', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final (ajustes, musica) = await montar(tester);

      // Uno sin temas todavía: avisa y no cambia nada.
      await tester.tap(find.text('Lofi').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('llega pronto'), findsOneWidget);
      expect(ajustes.musicAlbum, isNull, reason: 'sigue sin elegir: suena el de fábrica');
      expect(musica.album.id, kAlbumPorDefecto);

      // La quinta funda queda fuera: se desliza la estantería.
      await tester.drag(find.text('Analógico'), const Offset(-300, 0));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Ruido').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(ajustes.musicAlbum, 'ruido');
      expect(musica.album.id, 'ruido');

      // Levantar la aguja.
      await tester.tap(find.bySemanticsLabel('Levantar la aguja'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(ajustes.backgroundMusic, isFalse);
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
