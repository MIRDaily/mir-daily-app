import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../features/musica/catalogo_musica.dart';
import '../../features/splash/intro_music.dart' show TemaDeCarga;
import '../comun/variante.dart';
import 'tema_seda.dart';

/// La música propia de la variante D · Seda. Es EXCLUSIVA de la D: no la oyen Cartera, Órbita, Hoy
/// ni la app oficial.
///
/// Los temas no van en el código: se leen de dos carpetas, así que para cambiarlos basta con dejar o
/// quitar ficheros y volver a compilar.
///
///  - `assets/audio/seda/carga/`: el tema de la pantalla de carga. Suena una vez y no se repite,
///    aunque el usuario se quede mirando. Si hay varios ficheros, se usa el primero por orden
///    alfabético.
///  - `assets/audio/seda/fondo/`: el disco «Seda» del tocadiscos (Perfil → Música), el que suena
///    de fábrica. Sus temas van barajados, en un orden nuevo cada vez que se entra en la app y cada
///    vez que se acaba el disco (sin repetir seguido el último), y con un silencio entre uno y
///    otro, como sonaban antes del tocadiscos.
///
/// El tocadiscos también es solo de la D: [catalogo] es la estantería que ve `BackgroundMusic`.
/// Con la D, el disco de Seda delante y el resto detrás; con cualquier otra, solo la de siempre
/// ([kSoloLaDeSiempre]), elija lo que elija la D. En `todas` la variante se cambia con la pastilla
/// y el catálogo la sigue al momento.
///
/// El `pubspec.yaml` declara esas carpetas solo para los sabores `seda` y `todas`: las demás APK ni
/// las llevan. Una carpeta vacía deja la D sin disco propio (y sin tema de carga): suena como las
/// demás, pero con el tocadiscos.
///
/// Los ajustes son los de siempre (apagar la música, el volumen, silenciar la carga), y la de fondo
/// se sigue callando al responder.
class MusicaSeda {
  MusicaSeda(this._variante, {required List<String> carga, required List<String> fondo})
      : _carga = List.unmodifiable(carga),
        _fondo = List.unmodifiable(fondo) {
    _catalogo.value = _catalogoActual();
    _variante.addListener(() => _catalogo.value = _catalogoActual());
  }

  static const String carpetaCarga = 'assets/audio/seda/carga/';
  static const String carpetaFondo = 'assets/audio/seda/fondo/';

  /// El id del disco de Seda en ajustes. No cambiarlo: lo tienen los móviles.
  static const String idDisco = 'seda';

  /// Entre tema y tema del disco de Seda: el mismo silencio que había antes del tocadiscos (entonces
  /// era de 30 a 60 s al azar).
  static const Duration silencioEntreTemas = Duration(seconds: 45);

  static const Set<String> _extensiones = {'.mp3', '.m4a', '.aac', '.ogg', '.wav', '.flac'};

  final VarianteActual _variante;
  final List<String> _carga;
  final List<String> _fondo;

  final ValueNotifier<CatalogoMusica> _catalogo = ValueNotifier(kSoloLaDeSiempre);

  /// Para los tests y el diagnóstico: lo que se encontró en las carpetas.
  List<String> get temasDeCarga => _carga;
  List<String> get temasDeFondo => _fondo;

  bool get _activa => _variante.valor == Variante.d;

  /// La estantería del tocadiscos en este momento (ver la explicación de la clase).
  ValueListenable<CatalogoMusica> get catalogo => _catalogo;

  /// El disco de Seda, o `null` si la carpeta de fondo está vacía.
  late final AlbumMusica? disco = _fondo.isEmpty
      ? null
      : AlbumMusica(
          id: idDisco,
          titulo: 'Seda',
          vibe: 'Tonos cálidos',
          arte: ArtePortada.seda,
          paleta: const PaletaPortada(kFondoSeda, kAcentoSeda, kAcentoOscuroSeda, kAcentoProfundoSeda),
          pistas: [for (final ruta in _fondo) PistaMusica.recurso(tituloDe(ruta), ruta)],
          barajar: true,
          pausaEntrePistas: silencioEntreTemas,
        );

  CatalogoMusica _catalogoActual() {
    if (!_activa) return kSoloLaDeSiempre;
    final propio = disco;
    if (propio == null) return kCatalogoDeSiempre;
    return CatalogoMusica([propio, ...kCatalogoMusica], porDefecto: idDisco);
  }

  /// El nombre de un tema a partir de su fichero: «audio/seda/fondo/Warm Drift.mp3» → «Warm Drift».
  @visibleForTesting
  static String tituloDe(String ruta) {
    final nombre = ruta.substring(ruta.lastIndexOf('/') + 1);
    final punto = nombre.lastIndexOf('.');
    return (punto > 0 ? nombre.substring(0, punto) : nombre).replaceAll('_', ' ').trim();
  }

  /// Lee las dos carpetas del manifiesto de assets de la APK. Si falla, se queda sin temas y suena
  /// lo de siempre: la música no puede impedir que la app arranque.
  static Future<MusicaSeda> cargar(VarianteActual variante, {AssetBundle? bundle}) async {
    try {
      final manifiesto = await AssetManifest.loadFromAssetBundle(bundle ?? rootBundle);
      final assets = manifiesto.listAssets();
      return MusicaSeda(
        variante,
        carga: temasEn(assets, carpetaCarga),
        fondo: temasEn(assets, carpetaFondo),
      );
    } catch (e) {
      debugPrint('MusicaSeda: no se pudieron leer los temas ($e)');
      return MusicaSeda(variante, carga: const [], fondo: const []);
    }
  }

  /// Los ficheros de audio que están justo en [carpeta] (sin subcarpetas), por orden alfabético y
  /// con la ruta relativa a `assets/`, que es lo que espera `AssetSource`.
  ///
  /// Las claves del manifiesto vienen codificadas como URI (un espacio es `%20`). Se decodifican
  /// porque el `AssetBundle` las vuelve a codificar al cargarlas: así un nombre con espacios o
  /// tildes también funciona.
  @visibleForTesting
  static List<String> temasEn(Iterable<String> assets, String carpeta) {
    final temas = <String>[];
    for (final clave in assets) {
      final String ruta;
      try {
        ruta = Uri.decodeFull(clave);
      } catch (_) {
        continue;
      }
      if (!ruta.startsWith(carpeta)) continue;
      final nombre = ruta.substring(carpeta.length);
      if (nombre.isEmpty || nombre.contains('/') || nombre.startsWith('.')) continue;
      final punto = nombre.lastIndexOf('.');
      if (punto < 0 || !_extensiones.contains(nombre.substring(punto).toLowerCase())) continue;
      temas.add(ruta.substring('assets/'.length));
    }
    temas.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return temas;
  }

  /// Para `IntroMusic`: el tema de la carga, una sola vez. `null` fuera de la D o sin tema.
  TemaDeCarga? temaDeCarga() {
    if (!_activa || _carga.isEmpty) return null;
    return (asset: _carga.first, repetir: false);
  }
}
