import 'dart:ui' show Color;

/// Catálogo de la música de fondo: cada álbum es una «vibe» que el usuario
/// pone en el tocadiscos de Perfil > Música.
///
/// Hay tres clases de pista, y de ellas depende lo que pese:
///  - **Recurso**: viaja dentro de la APK. Solo la de siempre (`main.mp3`), para
///    que la app suene desde el primer arranque y sin red.
///  - **Remota**: vive en el bucket público `musica` de Supabase Storage y se
///    descarga la primera vez que se pone su álbum. Luego suena sin conexión.
///    No se usa R2 porque sus IPs están bloqueadas en España.
///  - **Ruido**: no hay fichero; se genera en el propio móvil la primera vez
///    (unos 900 KB en disco) y se queda en bucle.
///
/// Para añadir temas a un álbum: subir el fichero a `musica/<album>/` y
/// apuntarlo aquí con su tamaño exacto en bytes (sirve para detectar una
/// descarga cortada).
class AlbumMusica {
  const AlbumMusica({
    required this.id,
    required this.titulo,
    required this.vibe,
    required this.arte,
    required this.paleta,
    required this.pistas,
    this.bucle = false,
    this.ganancia = 1,
    this.pausaEntrePistas = const Duration(seconds: 4),
    this.descansoAlAcabar = true,
    this.barajar = false,
  });

  /// Lo que se guarda en ajustes. No cambiarlo nunca: lo tienen los móviles.
  final String id;

  /// El género, corto: es lo que se lee en la funda.
  final String titulo;

  /// El nombre del álbum, debajo del género.
  final String vibe;

  final ArtePortada arte;
  final PaletaPortada paleta;
  final List<PistaMusica> pistas;

  /// Una sola pista que se repite sin pausa ni fundidos (los ruidos). Pasar a
  /// la siguiente la cambia a mano.
  final bool bucle;

  /// Multiplicador del volumen. El ruido de banda ancha se oye mucho más que
  /// una canción al mismo nivel, así que se le baja.
  final double ganancia;

  /// Silencio entre pista y pista del mismo álbum.
  final Duration pausaEntrePistas;

  /// Si al acabar el álbum descansa 30-60 s antes de volver a empezar (como
  /// hacía siempre la música de fondo). Sin él, vuelve a la primera enseguida.
  final bool descansoAlAcabar;

  /// Si las pistas suenan en un orden al azar, nuevo cada vez que se entra en
  /// la app y cada vez que se acaba el álbum (nunca repite seguido el último
  /// tema). Es el disco propio de la variante Seda.
  final bool barajar;

  bool get tienePistas => pistas.isNotEmpty;

  /// Si suena sin descargar nada.
  bool get vieneDeSerie => pistas.isNotEmpty && pistas.every((p) => !p.esRemota);

  /// Lo que ocupa descargarlo entero, en bytes. 0 si no se descarga.
  int get bytesRemotos =>
      pistas.where((p) => p.esRemota).fold(0, (s, p) => s + p.bytes);
}

/// Una pista. Exactamente uno de [recurso], [archivo] o [ruido].
class PistaMusica {
  const PistaMusica.recurso(this.titulo, String this.recurso)
      : archivo = null,
        ruido = null,
        bytes = 0;

  const PistaMusica.remota(this.titulo, String this.archivo, {required this.bytes})
      : recurso = null,
        ruido = null;

  const PistaMusica.ruido(this.titulo, TipoRuido this.ruido)
      : recurso = null,
        archivo = null,
        bytes = 0;

  final String titulo;

  /// Ruta relativa a `assets/` (la que pide `AssetSource`).
  final String? recurso;

  /// Ruta dentro del bucket `musica`. También es su nombre en la caché.
  final String? archivo;

  final TipoRuido? ruido;

  /// Tamaño exacto del fichero remoto. 0 = no comprobar.
  final int bytes;

  bool get esRemota => archivo != null;
}

enum TipoRuido {
  /// El más grave y envolvente: suena a lluvia lejana o a avión.
  marron,

  /// Equilibrado, como el viento o una cascada.
  rosa,

  /// Pasado por un filtro suave: el blanco puro chirría.
  blanco,
}

/// Motivo generativo de la portada. Se pinta en el móvil: no hay imágenes.
enum ArtePortada { marca, atardecer, cinta, ondas, estatica, seda }

class PaletaPortada {
  const PaletaPortada(this.fondo, this.a, this.b, this.tinta);

  final Color fondo;
  final Color a;
  final Color b;

  /// Texto y trazos.
  final Color tinta;
}

/// El álbum que suena si el usuario no ha elegido nada: la de siempre.
const String kAlbumPorDefecto = 'clasica';

/// La de siempre: el tema que viene en la APK.
const AlbumMusica kAlbumDeSiempre = AlbumMusica(
  id: kAlbumPorDefecto,
  titulo: 'MIRDaily',
  vibe: 'La de siempre',
  arte: ArtePortada.marca,
  paleta: PaletaPortada(
    Color(0xFFE8A598),
    Color(0xFFFAF7F4),
    Color(0xFFC45B4B),
    Color(0xFF2C3E50),
  ),
  pistas: [PistaMusica.recurso('Tema principal', 'audio/main.mp3')],
);

/// Los álbumes, en el orden de la estantería.
///
/// Los que aún no tienen temas salen como «Próximamente» y no se pueden poner.
const List<AlbumMusica> kCatalogoMusica = [
  kAlbumDeSiempre,
  AlbumMusica(
    id: 'lofi',
    titulo: 'Lofi',
    vibe: 'Tarde de guardia',
    arte: ArtePortada.atardecer,
    paleta: PaletaPortada(
      Color(0xFF6B5B95),
      Color(0xFFF7B267),
      Color(0xFFF4845F),
      Color(0xFFFFF4E6),
    ),
    pistas: [],
  ),
  AlbumMusica(
    id: 'analogico',
    titulo: 'Analógico',
    vibe: 'Cinta cálida',
    arte: ArtePortada.cinta,
    paleta: PaletaPortada(
      Color(0xFFF3E3C7),
      Color(0xFFD9822B),
      Color(0xFF8C4A2F),
      Color(0xFF3B2A20),
    ),
    // En la app oficial lleva de prueba «Warm Drift», que en esta rama ya
    // suena en el disco propio de Seda: aquí, hasta que lleguen sus temas,
    // «Pronto».
    pistas: [],
  ),
  AlbumMusica(
    id: 'ambiente',
    titulo: 'Ambiente',
    vibe: 'Biblio de noche',
    arte: ArtePortada.ondas,
    paleta: PaletaPortada(
      Color(0xFF1F3B4D),
      Color(0xFF7FB7BE),
      Color(0xFFD3F3EE),
      Color(0xFFEAF6F6),
    ),
    pistas: [],
  ),
  AlbumMusica(
    id: 'ruido',
    titulo: 'Ruido',
    vibe: 'Tres colores',
    arte: ArtePortada.estatica,
    paleta: PaletaPortada(
      Color(0xFFEDE7E3),
      Color(0xFF8B6F5E),
      Color(0xFFE8A598),
      Color(0xFF2C3E50),
    ),
    bucle: true,
    ganancia: 0.55,
    pistas: [
      PistaMusica.ruido('Ruido marrón', TipoRuido.marron),
      PistaMusica.ruido('Ruido rosa', TipoRuido.rosa),
      PistaMusica.ruido('Ruido blanco', TipoRuido.blanco),
    ],
  ),
];

/// El álbum con ese id, o la de siempre si ya no existe (un id guardado de una
/// versión que lo tenía).
AlbumMusica albumPorId(String? id) =>
    kCatalogoMusica.where((a) => a.id == id).firstOrNull ?? kCatalogoMusica.first;

/// Los discos que se pueden poner en una app y cuál suena si el usuario no ha
/// elegido ninguno.
///
/// Cada app pasa el suyo a `BackgroundMusic`: la de siempre, [kCatalogoDeSiempre];
/// la variante Seda, el suyo (con sus temas delante, ver
/// `variantes/d_seda/musica_seda.dart`). Las demás variantes, [kSoloLaDeSiempre]:
/// no tienen tocadiscos y suenan como siempre, elija lo que elija la D.
class CatalogoMusica {
  const CatalogoMusica(this.albumes, {required this.porDefecto});

  /// En el orden de la estantería.
  final List<AlbumMusica> albumes;

  /// El id del que suena de fábrica.
  final String porDefecto;

  AlbumMusica get deFabrica =>
      albumes.where((a) => a.id == porDefecto).firstOrNull ?? albumes.first;

  /// El álbum con ese id; si no hay id (no ha elegido) o no está en este
  /// catálogo, el de fábrica.
  AlbumMusica porId(String? id) =>
      (id == null ? null : albumes.where((a) => a.id == id).firstOrNull) ?? deFabrica;
}

const CatalogoMusica kCatalogoDeSiempre =
    CatalogoMusica(kCatalogoMusica, porDefecto: kAlbumPorDefecto);

/// Sin tocadiscos: solo la de siempre.
const CatalogoMusica kSoloLaDeSiempre =
    CatalogoMusica([kAlbumDeSiempre], porDefecto: kAlbumPorDefecto);
