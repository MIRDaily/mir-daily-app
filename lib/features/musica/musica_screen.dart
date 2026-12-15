import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/audio/background_music.dart';
import '../../core/providers/settings_provider.dart';
import '../../shared/sticker/sticker.dart';
import 'almacen_musica.dart';
import 'catalogo_musica.dart';
import 'portadas.dart';
import 'tocadiscos/aspecto_tocadiscos.dart';
import 'tocadiscos/escena_tocadiscos.dart';

/// Ancho máximo de la columna de panel y discos en tablet.
const double _kAnchoColumna = 560;

/// Lo que ocupa en vertical, en tablet, todo menos el tocadiscos y los discos: cabecera, panel, pie
/// y márgenes. Sirve para decidir si los discos caben en dos filas.
const double _kAltoSinDiscos = 250;

/// Abre Perfil > Música con un fundido corto.
Future<void> abrirMusica(BuildContext context) => Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, __, ___) => const MusicaScreen(),
        transitionsBuilder: (_, anim, __, child) {
          final c = CurvedAnimation(parent: anim, curve: kEaseOut);
          return FadeTransition(
            opacity: c,
            child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(c), child: child),
          );
        },
      ),
    );

/// El ajuste de música: un tocadiscos en 3D y una estantería de álbumes, cada
/// uno con su vibe. Lo que se pone aquí es lo que suena al navegar por la app.
///
/// La estantería es la del catálogo que use [BackgroundMusic] (en la variante
/// Seda, con su propio disco delante y puesto de fábrica).
///
/// Mientras está abierta no hay nada que cargar de más: la escena se calcula
/// en el móvil y solo se repinta lo que se mueve. Al cerrarla, no queda nada
/// en marcha salvo la propia música.
class MusicaScreen extends StatefulWidget {
  const MusicaScreen({super.key});

  @override
  State<MusicaScreen> createState() => _MusicaScreenState();
}

class _MusicaScreenState extends State<MusicaScreen> {
  /// Álbum que se está descargando para ponerlo en cuanto llegue su primera
  /// pista. Si el usuario elige otro entretanto, gana el último.
  String? _esperando;
  int? _bytesEnDisco;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final albumes = context.read<BackgroundMusic>().catalogo.albumes;
      context.read<AlmacenMusica>().comprobarTodo(albumes).then((_) {
        if (mounted) _medir();
      });
    });
  }

  Future<void> _medir() async {
    final b = await context.read<AlmacenMusica>().bytesEnDisco();
    if (mounted) setState(() => _bytesEnDisco = b);
  }

  Future<void> _poner(AlbumMusica album) async {
    final ajustes = context.read<SettingsProvider>();
    final almacen = context.read<AlmacenMusica>();
    if (!album.tienePistas) {
      _aviso('${album.titulo} llega pronto.');
      return;
    }
    HapticFeedback.selectionClick();
    if (album.id == context.read<BackgroundMusic>().album.id) {
      if (!ajustes.backgroundMusic) await ajustes.setBackgroundMusic(true);
      return;
    }
    final estado = almacen.estado(album);
    if (album.vieneDeSerie || estado.sePuedePoner) {
      _esperando = null;
      await _cambiar(album);
      // Si quedó a medias, que baje lo que falta.
      if (!album.vieneDeSerie) almacen.descargar(album);
      return;
    }
    _esperando = album.id;
    final ok = await almacen.descargar(album);
    if (!mounted) return;
    _medir();
    if (ok && _esperando == album.id) {
      _esperando = null;
      await _cambiar(album);
    }
  }

  Future<void> _cambiar(AlbumMusica album) async {
    final ajustes = context.read<SettingsProvider>();
    await ajustes.setMusicAlbum(album.id);
    if (!ajustes.backgroundMusic) await ajustes.setBackgroundMusic(true);
    if (ajustes.backgroundMusicVolume < 0.05) await ajustes.setBackgroundMusicVolume(0.35);
  }

  void _alternarAguja() {
    final ajustes = context.read<SettingsProvider>();
    ajustes.setBackgroundMusic(!ajustes.backgroundMusic);
  }

  void _aviso(String texto) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto), behavior: SnackBarBehavior.floating));
  }

  Future<void> _borrar() async {
    final si = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Borrar la música descargada?'),
        content: const Text('Se libera el espacio. Cada álbum se vuelve a descargar al ponerlo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Borrar', style: TextStyle(color: kInk)),
          ),
        ],
      ),
    );
    if (si != true || !mounted) return;
    final ajustes = context.read<SettingsProvider>();
    final actual = context.read<BackgroundMusic>().album;
    await context.read<AlmacenMusica>().borrarDescargas();
    // Lo puesto ya no está en el móvil: vuelve el de fábrica.
    if (!actual.vieneDeSerie) await ajustes.setMusicAlbum(null);
    await _medir();
  }

  @override
  Widget build(BuildContext context) {
    final ajustes = context.watch<SettingsProvider>();
    final musica = context.watch<BackgroundMusic>();
    final almacen = context.watch<AlmacenMusica>();
    final enMarcha = ajustes.backgroundMusic && ajustes.backgroundMusicVolume > 0;

    final escena = EscenaTocadiscos(
      disco: musica.album,
      sonando: enMarcha,
      progreso: musica.progreso,
      onTocarDisco: _alternarAguja,
    );
    final panel = _Panel(
      child: _AhoraSuena(musica: musica, enMarcha: enMarcha, onAguja: _alternarAguja),
    );
    final albumes = musica.catalogo.albumes;
    // [ancho] = en rejilla, del ancho de la columna (tablet); sin él, la tira que se desliza.
    Widget estanteria({double? ancho, int porFila = 3}) => _Estanteria(
          albumes: albumes,
          seleccionado: musica.album.id,
          esperando: _esperando,
          almacen: almacen,
          onPoner: _poner,
          ancho: ancho,
          porFila: porFila,
        );
    Widget pie({bool alineado = false}) => _Pie(bytes: _bytesEnDisco, onBorrar: _borrar, alineado: alineado);
    const cabecera = _Cabecera();
    // En tablet, el panel, los discos y el pie van en una columna de ancho fijo: a lo ancho de la
    // pantalla, el deslizador se hacía larguísimo y la tira de discos se cortaba.
    final tablet = MediaQuery.sizeOf(context).shortestSide >= 600;
    Widget columna(double ancho, {int porFila = 3}) => SizedBox(
          width: ancho,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              panel,
              const SizedBox(height: 16),
              estanteria(ancho: ancho, porFila: porFila),
              pie(alineado: true),
            ],
          ),
        );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Aspecto.pegatina.fondo,
        body: Stack(
          children: [
            const Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _FondoPainter()))),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, c) {
                  final apaisada = c.maxWidth > c.maxHeight && c.maxWidth >= 640;
                  if (apaisada && tablet) {
                    // Tocadiscos a la izquierda; a la derecha, la columna centrada en alto.
                    return Row(
                      children: [
                        Expanded(
                          flex: 11,
                          child: Column(children: [cabecera, Expanded(child: escena)]),
                        ),
                        Expanded(
                          flex: 9,
                          child: LayoutBuilder(
                            builder: (context, d) => Center(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(8, 16, 24, 16),
                                child: columna(math.min(d.maxWidth - 32, _kAnchoColumna)),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  if (apaisada) {
                    return Row(
                      children: [
                        Expanded(
                          flex: 11,
                          child: Column(children: [cabecera, Expanded(child: escena)]),
                        ),
                        Expanded(
                          flex: 9,
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(8, 16, 20, 16),
                            children: [panel, const SizedBox(height: 14), estanteria(), pie()],
                          ),
                        ),
                      ],
                    );
                  }
                  if (tablet) {
                    // Tres por fila si al tocadiscos le queda al menos el 40 % del alto; si no (una
                    // tablet baja), todos en una fila, para que no se quede en miniatura.
                    final ancho = math.min(c.maxWidth - 48, _kAnchoColumna);
                    final alto = _Estanteria.altoRejilla(ancho, 3, albumes.length);
                    final porFila = c.maxHeight - _kAltoSinDiscos - alto >= 0.4 * c.maxHeight ? 3 : albumes.length;
                    return Column(
                      children: [
                        cabecera,
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: escena,
                          ),
                        ),
                        columna(ancho, porFila: porFila),
                        const SizedBox(height: 8),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      cabecera,
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: escena,
                        ),
                      ),
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: panel),
                      const SizedBox(height: 10),
                      estanteria(),
                      pie(),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Cabecera ---------------------------------------------------------------

class _Cabecera extends StatelessWidget {
  const _Cabecera();

  @override
  Widget build(BuildContext context) {
    const a = Aspecto.pegatina;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 16, 0),
      child: Row(
        children: [
          _BotonRedondo(
            icono: Icons.arrow_back_rounded,
            tam: 42,
            semantica: 'Volver',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Música',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: a.texto, height: 1.1)),
                Text('Suena al navegar y calla al responder',
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: TextStyle(fontSize: 12, color: a.textoSuave)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---- Panel de lo que suena --------------------------------------------------

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kInk, width: 2),
        boxShadow: inkShadow(4),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 6),
      child: child,
    );
  }
}

class _AhoraSuena extends StatelessWidget {
  const _AhoraSuena({required this.musica, required this.enMarcha, required this.onAguja});

  final BackgroundMusic musica;
  final bool enMarcha;
  final VoidCallback onAguja;

  String _linea() {
    if (!enMarcha) return 'Aguja levantada';
    if (musica.albumSonando.id != musica.album.id) return 'Suena la de siempre mientras baja';
    if (musica.enDescanso) return 'Un respiro entre temas';
    final pista = musica.pistaSonando;
    if (pista == null) return 'Poniendo el disco';
    final n = musica.albumSonando.pistas.length;
    // El número en la vuelta, no en la lista: un álbum que se baraja suena en
    // otro orden.
    final i = musica.numeroSonando;
    return n > 1 ? '${pista.titulo} · $i de $n' : pista.titulo;
  }

  @override
  Widget build(BuildContext context) {
    const a = Aspecto.pegatina;
    final album = musica.album;
    final ajustes = context.watch<SettingsProvider>();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album.titulo,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: a.texto, height: 1.15),
                  ),
                  const SizedBox(height: 2),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: Text(
                      _linea(),
                      key: ValueKey(_linea()),
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: TextStyle(fontSize: 13, color: a.textoSuave, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (album.pistas.length > 1)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _BotonRedondo(
                  icono: album.bucle ? Icons.tune_rounded : Icons.skip_next_rounded,
                  semantica: album.bucle ? 'Otro color de ruido' : 'Siguiente tema',
                  onTap: enMarcha ? musica.siguientePista : null,
                ),
              ),
            _BotonRedondo(
              principal: true,
              icono: enMarcha ? Icons.pause_rounded : Icons.play_arrow_rounded,
              semantica: enMarcha ? 'Levantar la aguja' : 'Poner la aguja',
              onTap: onAguja,
            ),
          ],
        ),
        _Volumen(valor: ajustes.backgroundMusicVolume),
      ],
    );
  }
}

class _Volumen extends StatelessWidget {
  const _Volumen({required this.valor});

  final double valor;

  @override
  Widget build(BuildContext context) {
    const a = Aspecto.pegatina;
    final ajustes = context.read<SettingsProvider>();
    return Row(
      children: [
        Icon(Icons.volume_mute_rounded, size: 18, color: a.textoSuave),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 8,
              activeTrackColor: a.acento,
              inactiveTrackColor: const Color(0xFFEFE7E3),
              thumbColor: Colors.white,
              overlayColor: a.acento.withValues(alpha: 0.15),
              thumbShape: const InkThumb(radius: 11),
              trackShape: const InkTrackShape(),
            ),
            child: Slider(
              value: valor,
              semanticFormatterCallback: (v) => 'Volumen ${(v * 100).round()} %',
              onChanged: (v) => ajustes.setBackgroundMusicVolume(v, persist: false),
              onChangeEnd: (v) => ajustes.setBackgroundMusicVolume(v),
            ),
          ),
        ),
        SizedBox(
          width: 38,
          child: Text(
            '${(valor * 100).round()}%',
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: a.textoSuave),
          ),
        ),
      ],
    );
  }
}

class _BotonRedondo extends StatelessWidget {
  const _BotonRedondo({
    required this.icono,
    required this.semantica,
    this.onTap,
    this.principal = false,
    this.tam = 48,
  });

  final IconData icono;
  final String semantica;
  final VoidCallback? onTap;
  final bool principal;
  final double tam;

  @override
  Widget build(BuildContext context) {
    final activo = onTap != null;
    return Semantics(
      button: true,
      enabled: activo,
      label: semantica,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: activo ? 1 : 0.4,
          child: Container(
            width: tam,
            height: tam,
            decoration: BoxDecoration(
              color: principal ? Aspecto.pegatina.acento : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: kInk, width: 2),
              boxShadow: inkShadow(3),
            ),
            child: Icon(icono, size: tam * 0.5, color: kInk),
          ),
        ),
      ),
    );
  }
}

// ---- Estantería -------------------------------------------------------------

class _Estanteria extends StatelessWidget {
  const _Estanteria({
    required this.albumes,
    required this.seleccionado,
    required this.esperando,
    required this.almacen,
    required this.onPoner,
    this.ancho,
    this.porFila = 3,
  });

  final List<AlbumMusica> albumes;
  final String seleccionado;
  final String? esperando;
  final AlmacenMusica almacen;
  final ValueChanged<AlbumMusica> onPoner;

  /// Con ancho (tablet), todos los discos a la vista en una rejilla de [porFila] por fila que lo
  /// llena; sin él (móvil), la tira que se desliza.
  final double? ancho;
  final int porFila;

  static double _hueco(int porFila) => porFila > 3 ? 12 : 16;
  static const double _entreFilas = 14;

  static double _ladoPara(double ancho, int porFila) =>
      ((ancho - _hueco(porFila) * (porFila - 1)) / porFila).floorToDouble();

  /// Alto de la rejilla de [n] discos en [ancho] (la funda, lo que asoma el disco y los dos textos).
  static double altoRejilla(double ancho, int porFila, int n) {
    final lado = _ladoPara(ancho, porFila);
    final filas = (n / porFila).ceil();
    return filas * (lado + 66) + (filas - 1) * _entreFilas;
  }

  Widget _funda(AlbumMusica album, double lado) => _Funda(
        album: album,
        lado: lado,
        estado: almacen.estado(album),
        puesto: album.id == seleccionado,
        esperando: album.id == esperando,
        onTap: () => onPoner(album),
      );

  @override
  Widget build(BuildContext context) {
    final a = ancho;
    if (a != null) {
      final lado = _ladoPara(a, porFila);
      return SizedBox(
        width: a,
        child: Wrap(
          spacing: _hueco(porFila),
          runSpacing: _entreFilas,
          children: [for (final album in albumes) _funda(album, lado)],
        ),
      );
    }
    return SizedBox(
      height: 186,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
        itemCount: albumes.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, i) => _funda(albumes[i], _Funda.ladoMovil),
      ),
    );
  }
}

class _Funda extends StatelessWidget {
  const _Funda({
    required this.album,
    required this.lado,
    required this.estado,
    required this.puesto,
    required this.esperando,
    required this.onTap,
  });

  final AlbumMusica album;

  /// El lado de la funda: [ladoMovil] en la tira; en la rejilla de tablet, lo que quepa.
  final double lado;
  final EstadoAlbum estado;
  final bool puesto;
  final bool esperando;
  final VoidCallback onTap;

  static const double ladoMovil = 112;

  /// En tablet las fundas crecen: los textos, un poco con ellas.
  double get _letra => (lado / ladoMovil).clamp(1.0, 1.15);
  double get _radio => 10 * (lado / ladoMovil).clamp(1.0, 1.4);

  String? _insignia() {
    switch (estado.fase) {
      case FaseAlbum.proximamente:
        return 'Pronto';
      case FaseAlbum.sinDescargar:
      case FaseAlbum.sinComprobar:
        if (estado.algunaLista) return null;
        final mb = album.bytesRemotos / (1024 * 1024);
        return '${mb.toStringAsFixed(mb < 10 ? 1 : 0)} MB';
      case FaseAlbum.error:
        return 'Reintentar';
      case FaseAlbum.descargando:
      case FaseAlbum.parcial:
      case FaseAlbum.lista:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    const a = Aspecto.pegatina;
    final pronto = estado.fase == FaseAlbum.proximamente;
    final bajando = estado.fase == FaseAlbum.descargando && !estado.algunaLista;
    final insignia = _insignia();

    return Semantics(
      button: true,
      selected: puesto,
      label: '${album.titulo}, ${album.vibe}'
          '${pronto ? ', próximamente' : ''}${puesto ? ', puesto' : ''}',
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: lado,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: lado + 18,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomCenter,
                  children: [
                    // El disco asoma por arriba de la funda del que está puesto.
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 420),
                      curve: kEaseOut,
                      top: puesto ? 0 : 18,
                      left: 8,
                      right: 8,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 300),
                        opacity: puesto ? 1 : 0,
                        child: _DiscoAsomado(album: album, lado: lado - 16),
                      ),
                    ),
                    Positioned(
                      top: 18,
                      left: 0,
                      right: 0,
                      child: AnimatedScale(
                        duration: const Duration(milliseconds: 260),
                        curve: kEaseOut,
                        scale: puesto ? 1.0 : 0.96,
                        child: Container(
                          width: lado,
                          height: lado,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(_radio),
                            border: Border.all(color: kInk, width: 2),
                            boxShadow: inkShadow(puesto ? 5 : 3),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(math.max(0, _radio - 2)),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (pronto)
                                  // Apagada: los que aún no tienen temas.
                                  ColorFiltered(
                                    colorFilter: const ColorFilter.matrix([
                                      0.5, 0.4, 0.1, 0, 30, //
                                      0.3, 0.6, 0.1, 0, 30,
                                      0.3, 0.4, 0.3, 0, 30,
                                      0, 0, 0, 1, 0,
                                    ]),
                                    child: CustomPaint(painter: PortadaPainter(album)),
                                  )
                                else
                                  CustomPaint(painter: PortadaPainter(album)),
                                if (bajando || esperando && estado.fase == FaseAlbum.descargando)
                                  _Progreso(valor: estado.progreso),
                                if (insignia != null)
                                  // Arriba: abajo está el nombre de la portada.
                                  Positioned(
                                    right: 6,
                                    top: 6,
                                    child: _Insignia(texto: insignia, aviso: estado.fase == FaseAlbum.error),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // Si no caben (fundas pequeñas), los textos se encogen; nunca se cortan.
              _Encoge(
                Text(
                  album.titulo,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 13.5 * _letra,
                    fontWeight: FontWeight.w900,
                    color: pronto ? a.textoSuave : a.texto,
                  ),
                ),
              ),
              _Encoge(
                Text(
                  album.vibe,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(fontSize: 11 * _letra, color: a.textoSuave),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Una línea que, si no cabe, se encoge hasta caber (alineada a la izquierda).
class _Encoge extends StatelessWidget {
  const _Encoge(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: child,
      );
}

class _DiscoAsomado extends StatelessWidget {
  const _DiscoAsomado({required this.album, required this.lado});

  final AlbumMusica album;
  final double lado;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: lado,
      height: lado,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [Color(0xFF3A4049), Color(0xFF1B1E23)], stops: [0.4, 1]),
        ),
        child: Center(
          child: SizedBox(
            width: lado * 0.36,
            height: lado * 0.36,
            child: ClipOval(child: CustomPaint(painter: PortadaPainter(album, conTexto: false))),
          ),
        ),
      ),
    );
  }
}

class _Progreso extends StatelessWidget {
  const _Progreso({required this.valor});

  final double valor;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.45),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 36,
              height: 36,
              child: CircularProgressIndicator(
                value: valor <= 0.01 ? null : valor,
                strokeWidth: 3.5,
                color: Colors.white,
                backgroundColor: Colors.white.withValues(alpha: 0.2),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${(valor * 100).round()}%',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _Insignia extends StatelessWidget {
  const _Insignia({required this.texto, this.aviso = false});

  final String texto;
  final bool aviso;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: aviso ? const Color(0xFFC4655A) : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: kInk, width: 1.5),
        boxShadow: inkShadow(1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (texto.endsWith('MB')) ...[
            const Icon(Icons.download_rounded, size: 12, color: kInk),
            const SizedBox(width: 2),
          ],
          Text(
            texto,
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: aviso ? Colors.white : kInk),
          ),
        ],
      ),
    );
  }
}

// ---- Pie --------------------------------------------------------------------

class _Pie extends StatelessWidget {
  const _Pie({required this.bytes, required this.onBorrar, this.alineado = false});

  final int? bytes;
  final VoidCallback onBorrar;

  /// En la columna de tablet: sin sangría, a ras de los discos.
  final bool alineado;

  @override
  Widget build(BuildContext context) {
    const a = Aspecto.pegatina;
    final b = bytes ?? 0;
    final texto = b < 64 * 1024
        ? 'Cada álbum se descarga al ponerlo'
        : 'Descargado: ${(b / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} MB';
    return Padding(
      padding: alineado ? const EdgeInsets.fromLTRB(2, 6, 0, 0) : const EdgeInsets.fromLTRB(20, 0, 12, 6),
      child: Row(
        children: [
          Icon(Icons.offline_pin_outlined, size: 15, color: a.textoSuave),
          const SizedBox(width: 6),
          Expanded(
            child: Text(texto, style: TextStyle(fontSize: 11.5, color: a.textoSuave, fontWeight: FontWeight.w600)),
          ),
          if (b >= 64 * 1024)
            TextButton(
              onPressed: onBorrar,
              style: TextButton.styleFrom(foregroundColor: a.texto, visualDensity: VisualDensity.compact),
              child: const Text('Borrar', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
            )
          else
            const SizedBox(height: 40),
        ],
      ),
    );
  }
}

// ---- Fondo ------------------------------------------------------------------

/// Papel de la marca con una trama de puntos muy suave, como las tarjetas.
class _FondoPainter extends CustomPainter {
  const _FondoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Aspecto.pegatina.fondo);
    final p = Paint()..color = const Color(0xFF2C3E50).withValues(alpha: 0.05);
    for (var y = 12.0; y < size.height; y += 22) {
      for (var x = 12.0; x < size.width; x += 22) {
        canvas.drawCircle(Offset(x, y), 1.3, p);
      }
    }
  }

  @override
  bool shouldRepaint(_FondoPainter old) => false;
}
