// «Crear con IA» desde un documento (mapas y flashcards): la parte pura, sin red ni Flutter.
// Puerto de la web: src/lib/mapas/ia/indice.ts (resumenSeleccion, estadoEntrada), libro.ts (tema a
// tema), src/lib/ia/precio.ts (claves y caracteresLibro), src/lib/carpetas/sugerir.ts (carpetaDeParte)
// y src/lib/flashcards/ia/tarjetas.ts (sanitizeTarjetas, paraGuardar).
//
// El índice local es más sencillo que el de la web: marcadores del PDF → títulos de las secciones (Word y
// PowerPoint) → una entrada por página. La web detecta además los títulos por el tamaño de letra; aquí,
// para un PDF sin marcadores (los de AMIR), está «Tema a tema», que saca el índice el servidor.

import '../services/carpetas.dart';
import 'creditos_ia.dart' show caracteresSeccion;
import 'ia.dart';

// ---- Lo que ofrece el servidor (GET /estado) ---------------------------------------------------------

class EstadoCrearIa {
  final int maxChars;
  final int maxPaginas;
  final int? maxCharsLibro;
  final int? maxPaginasLibro;
  final int maxTemas;
  final bool tablas;
  final bool libro;
  final List<int> niveles;
  final List<String> densidades;

  const EstadoCrearIa({
    required this.maxChars,
    required this.maxPaginas,
    this.maxCharsLibro,
    this.maxPaginasLibro,
    this.maxTemas = 40,
    this.tablas = false,
    this.libro = false,
    this.niveles = const [1, 2, 3, 4],
    this.densidades = const ['pocas', 'normal', 'muchas'],
  });

  static int? _n(Object? v) => v is num && v > 0 ? v.toInt() : null;

  factory EstadoCrearIa.fromJson(Map<String, dynamic> j) {
    final lim = j['limites'] is Map ? j['limites'] as Map : const {};
    final op = j['opciones'] is Map ? j['opciones'] as Map : const {};
    final niveles = j['niveles'] is List ? (j['niveles'] as List).whereType<int>().where((n) => n >= 1 && n <= 4).toList() : null;
    final dens = j['densidades'] is List ? (j['densidades'] as List).whereType<String>().toList() : null;
    return EstadoCrearIa(
      maxChars: _n(lim['maxChars']) ?? 120000,
      maxPaginas: _n(lim['maxPaginas']) ?? 120,
      maxCharsLibro: _n(lim['maxCharsLibro']),
      maxPaginasLibro: _n(lim['maxPaginasLibro']),
      maxTemas: _n(lim['maxTemas']) ?? 40,
      tablas: op['tablas'] == true,
      libro: op['libro'] == true,
      niveles: niveles == null || niveles.isEmpty ? const [1, 2, 3, 4] : niveles,
      densidades: dens == null || dens.isEmpty ? const ['pocas', 'normal', 'muchas'] : dens,
    );
  }
}

// ---- Índice y selección («Qué parte usar») ------------------------------------------------------------

class EntradaIndice {
  final String key;
  final String titulo;
  final int nivel; // 1 o 2
  final int desde;
  final int hasta;
  final int? paginaDesde;
  final int? paginaHasta;
  final int caracteres;

  const EntradaIndice({
    required this.key,
    required this.titulo,
    required this.nivel,
    required this.desde,
    required this.hasta,
    this.paginaDesde,
    this.paginaHasta,
    this.caracteres = 0,
  });
}

int _chars(List<Seccion> s, int a, int b) {
  var n = 0;
  for (var i = a; i <= b && i < s.length; i++) {
    n += s[i].texto.length + (s[i].titulo?.length ?? 0);
  }
  return n;
}

String _corto(String s, int max) {
  final t = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length > max ? '${t.substring(0, max - 1)}…' : t;
}

/// El índice del documento sin preguntar al servidor.
List<EntradaIndice> indiceLocal(Extraido x) {
  final s = x.secciones;
  if (s.isEmpty) return const [];
  EntradaIndice entrada(String key, String titulo, int nivel, int desde, int hasta) => EntradaIndice(
        key: key,
        titulo: titulo,
        nivel: nivel,
        desde: desde,
        hasta: hasta,
        paginaDesde: s[desde].pagina,
        paginaHasta: s[hasta].pagina,
        caracteres: _chars(s, desde, hasta),
      );

  // 1) Marcadores del PDF (una sección por página).
  final marcas = (x.marcadores ?? const <Marcador>[])
      .map((m) => (m: m, i: s.indexWhere((z) => z.pagina == m.pagina)))
      .where((e) => e.i >= 0)
      .toList();
  if (marcas.length >= 2 || (marcas.length == 1 && marcas.first.i > 0)) {
    final out = <EntradaIndice>[];
    if (marcas.first.i > 0) out.add(entrada('inicio', 'Inicio', 1, 0, marcas.first.i - 1));
    for (var k = 0; k < marcas.length; k++) {
      final m = marcas[k];
      // Hasta el siguiente marcador de su nivel o de uno más alto (o el final).
      var fin = s.length - 1;
      for (var j = k + 1; j < marcas.length; j++) {
        if (marcas[j].m.nivel <= m.m.nivel) {
          fin = marcas[j].i - 1 < m.i ? m.i : marcas[j].i - 1;
          break;
        }
      }
      out.add(entrada('m$k', _corto(m.m.titulo, 90), m.m.nivel <= 1 ? 1 : 2, m.i, fin));
    }
    return out;
  }

  // 2) Secciones con título (Word por apartados, PowerPoint por diapositivas).
  if (s.where((z) => (z.titulo ?? '').trim().isNotEmpty).length >= 2) {
    return [
      for (var i = 0; i < s.length; i++)
        entrada('s$i', _corto((s[i].titulo ?? '').trim().isNotEmpty ? s[i].titulo! : s[i].texto, 90), 1, i, i),
    ];
  }

  // 3) Una entrada por página, con su primera línea.
  return [
    for (var i = 0; i < s.length; i++)
      entrada('p$i', '${x.unidad == 'diapositiva' ? 'Diapositiva' : 'Página'} ${s[i].pagina ?? i + 1} · ${_corto(s[i].texto, 60)}', 1, i, i),
  ];
}

/// Tema a tema: los temas del servidor y sus apartados.
List<EntradaIndice> entradasDeTemas(List<TemaIndice> temas, List<Seccion> s) {
  int? pag(int i) => i >= 0 && i < s.length ? s[i].pagina : null;
  final out = <EntradaIndice>[];
  for (var k = 0; k < temas.length; k++) {
    final t = temas[k];
    out.add(EntradaIndice(key: 't$k', titulo: t.titulo, nivel: 1, desde: t.desde, hasta: t.hasta, paginaDesde: pag(t.desde), paginaHasta: pag(t.hasta), caracteres: _chars(s, t.desde, t.hasta)));
    for (var j = 0; j < t.apartados.length; j++) {
      final a = t.apartados[j];
      final sig = j + 1 < t.apartados.length ? t.apartados[j + 1] : null;
      final hasta = sig != null ? (sig.desde > a.desde ? sig.desde : a.desde) : t.hasta;
      out.add(EntradaIndice(key: 't${k}a$j', titulo: a.titulo, nivel: 2, desde: a.desde, hasta: hasta, paginaDesde: pag(a.desde), paginaHasta: pag(hasta), caracteres: _chars(s, a.desde, hasta)));
    }
  }
  return out;
}

enum EstadoEntrada { todo, parte, nada }

EstadoEntrada estadoEntrada(EntradaIndice e, Set<int> sel) {
  var n = 0;
  for (var i = e.desde; i <= e.hasta; i++) {
    if (sel.contains(i)) n++;
  }
  return n == 0 ? EstadoEntrada.nada : (n == e.hasta - e.desde + 1 ? EstadoEntrada.todo : EstadoEntrada.parte);
}

/// Marca o desmarca el rango de una entrada.
Set<int> alternarEntrada(EntradaIndice e, Set<int> sel) {
  final marcar = estadoEntrada(e, sel) != EstadoEntrada.todo;
  final out = {...sel};
  for (var i = e.desde; i <= e.hasta; i++) {
    marcar ? out.add(i) : out.remove(i);
  }
  return out;
}

/// «págs. 3–5», «pág. 7», «diaps. 2–9».
String rangoLabel(EntradaIndice e, String unidad) {
  if (e.paginaDesde == null) return '';
  final corto = unidad == 'diapositiva' ? 'diap' : 'pág';
  return e.paginaHasta != null && e.paginaHasta != e.paginaDesde ? '${corto}s. ${e.paginaDesde}–${e.paginaHasta}' : '$corto. ${e.paginaDesde}';
}

class Seleccion {
  final List<Seccion> elegidas;
  final int caracteres;
  final int paginas;
  const Seleccion(this.elegidas, this.caracteres, this.paginas);
}

Seleccion resumenSeleccion(List<Seccion> secciones, Set<int> sel) {
  final elegidas = [for (var i = 0; i < secciones.length; i++) if (sel.contains(i)) secciones[i]];
  final caracteres = elegidas.fold<int>(0, (n, s) => n + s.texto.length + (s.titulo?.length ?? 0));
  // Word no tiene páginas: se estiman como al leerlo (≈ 2.500 caracteres por página).
  final int paginas;
  if (elegidas.any((s) => s.pagina != null)) {
    paginas = {for (var k = 0; k < elegidas.length; k++) elegidas[k].pagina ?? -k}.length;
  } else {
    final p = (caracteres / 2500).round();
    paginas = elegidas.isEmpty ? 0 : (p < 1 ? 1 : p);
  }
  return Seleccion(elegidas, caracteres, paginas);
}

/// Si cabe, todo marcado; si no, nada marcado (y el índice abierto para elegir una parte).
bool cabeEntero(Extraido x, EstadoCrearIa e) => x.caracteres <= e.maxChars && x.paginas <= e.maxPaginas;

// ---- Tema a tema ---------------------------------------------------------------------------------------

typedef RangoTema = ({String titulo, int desde, int hasta});

class EnvioLibro {
  final List<Seccion> secciones;
  final List<RangoTema> temas;
  final int caracteres;
  const EnvioLibro(this.secciones, this.temas, this.caracteres);
}

/// Solo viaja lo marcado DENTRO de algún tema, con los rangos rehechos sobre lo que se manda.
EnvioLibro temasParaEnviar(List<Seccion> secciones, Set<int> sel, List<TemaIndice> temas) {
  final enviadas = <Seccion>[];
  final rangos = <RangoTema>[];
  for (final t in temas) {
    final desde = enviadas.length;
    for (var i = t.desde; i <= t.hasta && i < secciones.length; i++) {
      if (sel.contains(i)) enviadas.add(secciones[i]);
    }
    if (enviadas.length > desde) rangos.add((titulo: t.titulo, desde: desde, hasta: enviadas.length - 1));
  }
  final caracteres = enviadas.fold<int>(0, (n, s) => n + s.texto.length + (s.titulo?.length ?? 0));
  return EnvioLibro(enviadas, rangos, caracteres);
}

List<int> charsPorTema(EnvioLibro e) => [for (final t in e.temas) _chars(e.secciones, t.desde, t.hasta)];

/// Lo que el servidor procesa (y cobra) tema a tema: la suma de los temas; uno sin texto no paga su fijo.
({int caracteres, int llamadas}) caracteresLibro(List<Seccion> secciones, List<RangoTema> temas) {
  var caracteres = 0;
  var llamadas = 0;
  for (final t in temas) {
    var n = 0;
    var alguna = false;
    for (var i = t.desde; i <= t.hasta && i < secciones.length; i++) {
      final c = caracteresSeccion(secciones[i]);
      if (c > 0) alguna = true;
      n += c;
    }
    if (alguna) {
      llamadas++;
      caracteres += n;
    }
  }
  return (caracteres: caracteres, llamadas: llamadas < 1 ? 1 : llamadas);
}

// ---- Mapas ---------------------------------------------------------------------------------------------

String claveMapa(String modo, bool tablas) => 'mapa:$modo${tablas ? '+tablas' : ''}';

const Map<String, double> nodosPorRaiz = {'esquema': 0.5, 'detalle': 0.7};

int nodosAprox(int caracteres, String modo) {
  final n = ((nodosPorRaiz[modo] ?? 0.5) * _raiz(caracteres)).round();
  return n < 5 ? 5 : n;
}

int nodosLibro(List<int> charsPorTema, String modo) => charsPorTema.fold(0, (n, c) => n + nodosAprox(c, modo));

double _raiz(int n) {
  if (n <= 0) return 0;
  var x = n.toDouble();
  for (var i = 0; i < 30; i++) {
    x = (x + n / x) / 2;
  }
  return x;
}

/// Segundos que suele tardar (mínimo y máximo), como el «10–20 s» de la web.
({int min, int max}) segundosAprox(int caracteres, {bool libro = false}) {
  final a = (caracteres / (libro ? 18000 : 6000)).round();
  final b = (caracteres / (libro ? 10500 : 3500)).round() + (libro ? 10 : 0);
  return (min: a < 5 ? 5 : a, max: b < 10 ? 10 : b);
}

/// Tema a tema en UN mapa grande: una raíz con el nombre del documento y cada tema plegado debajo.
Map<String, dynamic> unirTemas(String titulo, List<({String titulo, Map<String, dynamic> doc})> temas) {
  final nodes = <Map<String, dynamic>>[
    {'id': 'libro', 'parentId': null, 'text': titulo, 'category': 'general'},
  ];
  for (var k = 0; k < temas.length; k++) {
    final t = temas[k];
    final lista = t.doc['nodes'] is List ? (t.doc['nodes'] as List).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList() : <Map<String, dynamic>>[];
    final raiz = lista.where((n) => n['parentId'] == null).firstOrNull;
    if (raiz == null) continue;
    String id(Object? x) => 't${k + 1}-$x';
    nodes.add({'id': id(raiz['id']), 'parentId': 'libro', 'text': t.titulo, 'category': 'general', 'collapsed': true});
    for (final n in lista) {
      if (identical(n, raiz)) continue;
      nodes.add({...n, 'id': id(n['id']), 'parentId': n['parentId'] != null ? id(n['parentId']) : id(raiz['id'])});
    }
  }
  return {'version': 1, 'nodes': nodes};
}

/// Nodos de un documento de la IA (árbol `nodes` o grafo).
int nodosDeDoc(Object? doc) => doc is Map && doc['nodes'] is List ? (doc['nodes'] as List).length : 0;

// ---- Carpetas tema a tema ------------------------------------------------------------------------------

/// Con la carpeta SUGERIDA a nivel de tema, cada parte busca su tema dentro de la asignatura.
Carpeta baseParaPartes(Carpeta c, {required bool sugerida}) =>
    sugerida && c.topicId != null ? Carpeta(subjectId: c.subjectId) : c;

/// La carpeta de una parte (un tema del documento) dentro de la asignatura elegida.
Carpeta carpetaDeParte(List<AsignaturaCatalogo> arbol, Carpeta elegida, String tituloParte) {
  if (elegida.subjectId == null || elegida.topicId != null) return elegida;
  final asig = arbol.where((a) => a.id == elegida.subjectId).firstOrNull;
  if (asig == null) return elegida;
  ({int id, double p})? mejor;
  for (final t in asig.temas) {
    final p = parecidoCarpeta(tituloParte, t.nombre);
    if (mejor == null || p > mejor.p) mejor = (id: t.id, p: p);
  }
  return mejor != null && mejor.p >= 0.6 ? Carpeta(subjectId: asig.id, topicId: mejor.id) : elegida;
}

// ---- Flashcards ----------------------------------------------------------------------------------------

String claveFlashcards(String origen) => 'flashcards:$origen';

const Map<String, ({String titulo, String descripcion})> kDensidadesFlash = {
  'pocas': (titulo: 'Pocas', descripcion: 'Lo esencial de cada tema.'),
  'normal': (titulo: 'Normal', descripcion: 'Un repaso completo.'),
  'muchas': (titulo: 'Muchas', descripcion: 'Casi cada dato examinable.'),
};

const Map<int, String> kDescripcionNivel = {
  1: 'Lo nuclear: definición, causa, clínica típica.',
  2: 'Diagnóstico y tratamiento de elección, asociaciones.',
  3: 'Cifras, criterios, segunda línea, diferenciales.',
  4: 'Letra pequeña y trampas MIR.',
};

const Map<String, double> _porRaizFlash = {'pocas': 0.2, 'normal': 0.42, 'muchas': 0.75};

/// Tarjetas que saldrán DE VERDAD (no las que se piden: el modelo da más), como la web.
int tarjetasAprox(int caracteres, String densidad, int nNiveles) {
  final n = ((_porRaizFlash[densidad] ?? 0.42) * _raiz(caracteres < 0 ? 0 : caracteres) * (0.4 + 0.15 * nNiveles)).round();
  return n < 6 ? 6 : n;
}

class OrigenTarjeta {
  final int? pagina;
  final int? diapositiva;
  final String? seccion;
  final String? dudoso; // anclaje | tratamiento
  final String? fragmento;
  const OrigenTarjeta({this.pagina, this.diapositiva, this.seccion, this.dudoso, this.fragmento});
}

class TarjetaIa {
  final String tema;
  final int nivel;
  final String pregunta;
  final String respuesta;
  final OrigenTarjeta? ia;

  /// Tema a tema: el tema del libro (cada uno va a su grupo).
  final String? grupo;

  const TarjetaIa({required this.tema, required this.nivel, required this.pregunta, required this.respuesta, this.ia, this.grupo});

  bool get dudosa => ia?.dudoso != null;

  TarjetaIa conGrupo(String g) => TarjetaIa(tema: tema, nivel: nivel, pregunta: pregunta, respuesta: respuesta, ia: ia, grupo: g);
}

String _txt(Object? v, int max) {
  if (v is! String) return '';
  final t = v.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length > max ? t.substring(0, max) : t;
}

int? _ent(Object? v) => v is int && v >= 1 && v <= 100000 ? v : null;

/// Lo que manda el servidor → tarjetas válidas (lo demás se ignora). Mismos topes que la web.
List<TarjetaIa> sanitizeTarjetas(Object? raw) {
  if (raw is! List) return const [];
  final out = <TarjetaIa>[];
  for (final x in raw.take(2000)) {
    if (x is! Map) continue;
    final pregunta = _txt(x['pregunta'], 300);
    final respuesta = _txt(x['respuesta'], 200);
    final nivel = x['nivel'];
    if (pregunta.isEmpty || respuesta.isEmpty || nivel is! int || nivel < 1 || nivel > 4) continue;
    final o = x['ia'] is Map ? x['ia'] as Map : null;
    final dudoso = o?['dudoso'] == 'anclaje' || o?['dudoso'] == 'tratamiento' ? o!['dudoso'] as String : null;
    final origen = o == null
        ? null
        : OrigenTarjeta(
            pagina: _ent(o['pagina']),
            diapositiva: _ent(o['diapositiva']),
            seccion: _txt(o['seccion'], 80).isEmpty ? null : _txt(o['seccion'], 80),
            dudoso: dudoso,
            fragmento: _txt(o['fragmento'], 282).isEmpty ? null : _txt(o['fragmento'], 282),
          );
    final tema = _txt(x['tema'], 120);
    out.add(TarjetaIa(tema: tema.isEmpty ? 'General' : tema, nivel: nivel, pregunta: pregunta, respuesta: respuesta, ia: origen));
  }
  return out;
}

/// El cuerpo de POST /flashcard-decks/:id/cards/bulk: cada tarjeta con su origen si se sabe.
List<Map<String, dynamic>> paraGuardar(List<TarjetaIa> tarjetas, {String? nombre, String? unidad}) => [
      for (final t in tarjetas)
        if (t.pregunta.trim().isNotEmpty && t.respuesta.trim().isNotEmpty)
          () {
            final page = t.ia?.pagina ?? t.ia?.diapositiva;
            final source = <String, dynamic>{
              if (nombre != null && nombre.isNotEmpty) 'name': nombre.length > 160 ? nombre.substring(0, 160) : nombre,
              if (page != null) 'page': page,
              if (page != null) 'unit': t.ia?.diapositiva != null ? 'diapositiva' : (unidad ?? 'pagina'),
              if (t.ia?.fragmento != null) 'snippet': t.ia!.fragmento,
            };
            return <String, dynamic>{
              'front': t.pregunta.trim(),
              'back': t.respuesta.trim(),
              'topic': t.tema.trim().isEmpty ? null : (t.tema.trim().length > 120 ? t.tema.trim().substring(0, 120) : t.tema.trim()),
              'level': t.nivel,
              if (source.isNotEmpty) 'source': source,
            };
          }(),
    ];

/// Clave para casar una tarjeta generada con la guardada (el servidor devuelve su anverso).
String claveTarjeta(String front) => front.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();

/// El backend exige 3 caracteres en el nombre de un grupo.
String nombreDeGrupo(String n) {
  final t = n.trim();
  if (t.length >= 3) return t.length > 80 ? t.substring(0, 80) : t;
  return '${t.isEmpty ? 'Flashcards' : t} (IA)';
}
