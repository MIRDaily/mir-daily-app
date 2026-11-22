import 'package:flutter/material.dart';

import '../../core/models/tutoriales.dart';
import '../../features/decks/decks_screen.dart';
import '../../features/electros/electros_hub_screen.dart';
import '../../features/flashcards/flashcards_screen.dart';
import '../../features/library/library_screen.dart';
import '../../features/mapas/mapas_screen.dart';
import '../../features/medguess/medguess_screen.dart';
import '../../features/minijuegos/gramswipe_screen.dart';
import '../../features/minijuegos/minijuegos_screen.dart';
import '../../features/resumenes/resumenes_screen.dart';
import '../../features/simulacro/simulacro_screen.dart';
import 'ruta_espacial.dart';

/// Una herramienta de Studio (o un minijuego). Su INTERIOR es la pantalla de siempre, sin tocar:
/// lo que cambia en cada variante es la tarjeta que lleva a ella y el camino hasta esa tarjeta.
class Herramienta {
  final String id;
  final String titulo;
  final String subtitulo;
  final String etiqueta;
  final IconData icono;
  final Color color;

  /// La ancla del tutorial de Studio que la señala, si la tiene.
  final String? ancla;

  /// Más palabras por las que la encuentra el buscador de la variante C.
  final List<String> claves;
  final Widget Function() pantalla;

  const Herramienta({
    required this.id,
    required this.titulo,
    required this.subtitulo,
    required this.etiqueta,
    required this.icono,
    required this.color,
    required this.pantalla,
    this.ancla,
    this.claves = const [],
  });
}

Widget _mazos() => const DecksScreen();
Widget _flashcards() => const FlashcardsScreen();
Widget _simulacros() => const SimulacroScreen();
Widget _electros() => const ElectrosHubScreen();
Widget _mapas() => const MapasScreen();
Widget _resumenes() => const ResumenesScreen();
Widget _biblioteca() => const LibraryScreen();
Widget _minijuegos() => const MinijuegosScreen();
Widget _gramswipe() => const GramSwipeScreen();
Widget _medguess() => const MedGuessScreen();

/// Las ocho tarjetas de la portada de Studio de siempre, en su orden y con sus textos.
const List<Herramienta> herramientasStudio = [
  Herramienta(
    id: 'mazos',
    titulo: 'Mazos',
    subtitulo: 'Repaso espaciado de tus preguntas guardadas para retenerlas a largo plazo.',
    etiqueta: 'Dominio',
    icono: Icons.layers_rounded,
    color: Color(0xFFE8A598),
    ancla: anclaStudioMazos,
    claves: ['repaso', 'guardadas', 'espaciado', 'decks'],
    pantalla: _mazos,
  ),
  Herramienta(
    id: 'flashcards',
    titulo: 'Flashcards',
    subtitulo: 'Crea y repasa tus propias tarjetas, con anverso y reverso.',
    etiqueta: 'Tarjetas',
    icono: Icons.style_rounded,
    color: Color(0xFFD68C7F),
    ancla: anclaStudioFlashcards,
    claves: ['tarjetas', 'anki', 'fsrs'],
    pantalla: _flashcards,
  ),
  Herramienta(
    id: 'simulacros',
    titulo: 'Simulacros',
    subtitulo: 'Crea exámenes a medida por asignatura y tema, con corrección e historial.',
    etiqueta: 'Exámenes',
    icono: Icons.quiz_rounded,
    color: Color(0xFF6E8E6B),
    ancla: anclaStudioSimulacros,
    claves: ['examen', 'test', 'historial', 'preguntas'],
    pantalla: _simulacros,
  ),
  Herramienta(
    id: 'electros',
    titulo: 'Electros',
    subtitulo: 'Aprende a leer el ECG en la Academia y practica con el explorador de 12 derivaciones.',
    etiqueta: 'ECG',
    icono: Icons.monitor_heart_rounded,
    color: Color(0xFFC45B4B),
    claves: ['ecg', 'electrocardiograma', 'academia', 'explorador'],
    pantalla: _electros,
  ),
  Herramienta(
    id: 'mapas',
    titulo: 'Mapas mentales',
    subtitulo: 'Tus mapas de la web: míralos, cambia textos, añade ramas y recoloca nodos.',
    etiqueta: 'Mapas',
    icono: Icons.account_tree_rounded,
    color: Color(0xFFE8A598),
    claves: ['mapa', 'esquema', 'nodos'],
    pantalla: _mapas,
  ),
  Herramienta(
    id: 'resumenes',
    titulo: 'Resúmenes',
    subtitulo: 'Párrafos con los datos clave tapados, para repasar destapando y autoevaluando.',
    etiqueta: 'Huecos',
    icono: Icons.text_snippet_rounded,
    color: Color(0xFF7BA7C4),
    claves: ['resumen', 'huecos', 'apuntes', 'parrafos'],
    pantalla: _resumenes,
  ),
  Herramienta(
    id: 'biblioteca',
    titulo: 'Biblioteca',
    subtitulo: 'Tu material por asignatura y tema, junto a las preguntas MIR de cada uno.',
    etiqueta: 'Carpetas',
    icono: Icons.local_library_rounded,
    color: Color(0xFF7D8A96),
    claves: ['guias', 'guia', 'carpetas', 'asignaturas', 'temas', 'material'],
    pantalla: _biblioteca,
  ),
  Herramienta(
    id: 'minijuegos',
    titulo: 'Minijuegos',
    subtitulo: 'GramSwipe para clasificar antibióticos y MedGuess, el reto médico del día.',
    etiqueta: 'Juego rápido',
    icono: Icons.sports_esports_rounded,
    color: Color(0xFF8BA888),
    claves: ['juegos', 'gramswipe', 'medguess'],
    pantalla: _minijuegos,
  ),
];

const Herramienta herramientaGramSwipe = Herramienta(
  id: 'gramswipe',
  titulo: 'GramSwipe',
  subtitulo: 'Clasifica antibióticos deslizando.',
  etiqueta: 'Minijuego',
  icono: Icons.swipe_rounded,
  color: Color(0xFF8BA888),
  claves: ['antibioticos', 'gram', 'minijuego'],
  pantalla: _gramswipe,
);

const Herramienta herramientaMedGuess = Herramienta(
  id: 'medguess',
  titulo: 'MedGuess',
  subtitulo: 'El reto médico del día.',
  etiqueta: 'Reto del día',
  icono: Icons.spellcheck_rounded,
  color: Color(0xFFB08BC4),
  claves: ['reto', 'adivina', 'palabra', 'minijuego'],
  pantalla: _medguess,
);

/// Todas, para el buscador y para los tests de alcance.
const List<Herramienta> todasLasHerramientas = [
  ...herramientasStudio,
  herramientaGramSwipe,
  herramientaMedGuess,
];

Herramienta herramientaPorId(String id) => todasLasHerramientas.firstWhere((h) => h.id == id);

/// Abre una pantalla en el Navigator raíz. Si se sabe de dónde sale (la tarjeta que se ha tocado),
/// crece desde ahí; si no, entra como cualquier pantalla de la app.
Future<T?> abrirPantalla<T>(BuildContext context, Widget pantalla, {Rect? desde, double radio = 22}) {
  final navegador = Navigator.of(context, rootNavigator: true);
  if (desde == null) {
    return navegador.push<T>(MaterialPageRoute(builder: (_) => pantalla));
  }
  return navegador.push<T>(RutaEspacial<T>(desde: desde, radio: radio, builder: (_) => pantalla));
}

/// El rectángulo que ocupa en pantalla el widget de [context] (para que lo abierto crezca desde ahí).
Rect? rectDe(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

Future<T?> abrirHerramienta<T>(BuildContext context, Herramienta h, {Rect? desde}) =>
    abrirPantalla<T>(context, h.pantalla(), desde: desde);
