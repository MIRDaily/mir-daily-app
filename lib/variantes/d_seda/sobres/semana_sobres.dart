import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tema_seda.dart' show relojSeda;

// Los sobres semanales de la D (Pruebas complementarias y Electros): uno por semana, de lunes a
// domingo en la hora del móvil. El daily sigue siendo diario.

/// La semana ISO de [d] («2026-W48»): la del jueves de esa semana, que es como la cuenta la ISO.
String claveSemana(DateTime d) {
  // En UTC: con la hora local, un cambio de hora haría que un día durase 23 horas y la resta de
  // días saliera corta.
  final dia = DateTime.utc(d.year, d.month, d.day);
  final jueves = dia.add(Duration(days: DateTime.thursday - dia.weekday));
  final semana = 1 + jueves.difference(DateTime.utc(jueves.year, 1, 1)).inDays ~/ 7;
  return '${jueves.year}-W${semana.toString().padLeft(2, '0')}';
}

/// El número de la semana ISO de [d] (el «48» de «2026-W48»).
int numeroSemana(DateTime d) => int.parse(claveSemana(d).split('-W').last);

/// Cuándo sale el sobre siguiente: el lunes que viene a medianoche.
DateTime proximoLunes(DateTime ahora) => DateTime(ahora.year, ahora.month, ahora.day + (8 - ahora.weekday));

/// «Nuevo sobre en 3 días», «… en 1 día y 5 h», «… en 4 h 12 min».
String cuentaAtrasSemanal(DateTime ahora) {
  final falta = proximoLunes(ahora).difference(ahora);
  final dias = falta.inHours ~/ 24;
  final horas = falta.inHours % 24;
  if (dias >= 2) return 'Nuevo sobre en $dias días';
  if (dias == 1) return horas == 0 ? 'Nuevo sobre en 1 día' : 'Nuevo sobre en 1 día y $horas h';
  final m = falta.inMinutes % 60;
  if (horas == 0) return 'Nuevo sobre en $m min';
  return 'Nuevo sobre en $horas h $m min';
}

/// «Quedan 3 días» para abrir el de esta semana (en la pastilla del sobre aún cerrado).
String quedaSemana(DateTime ahora) {
  final falta = proximoLunes(ahora).difference(ahora);
  final dias = falta.inHours ~/ 24;
  if (dias >= 2) return 'Quedan $dias días';
  if (dias == 1) return 'Queda 1 día';
  return 'Último día';
}

/// El sobre de Pruebas de esta semana: si ya está hecho y qué se contestó. MAQUETA: se guarda en el
/// móvil; con la fuente real, lo diría el servidor (que es quien debe validar que es uno por semana).
class SemanaPruebas extends ChangeNotifier {
  static const String clave = 'seda.sobres.pruebas';

  bool _cargado = false;
  bool get cargado => _cargado;

  String? _semana;
  List<String> _ids = const [];
  List<int> _elegidas = const [];
  bool _vivo = true;

  /// La semana de hoy, según el reloj de la D.
  String get semanaActual => claveSemana(relojSeda());

  /// Si el de esta semana ya está hecho (si cambia la semana, deja de estarlo sin tocar nada).
  bool get hecho => _semana != null && _semana == semanaActual;

  /// Las preguntas que salieron y lo que se eligió en cada una (solo si [hecho]).
  List<String> get ids => hecho ? _ids : const [];
  List<int> get elegidas => hecho ? _elegidas : const [];

  Future<void> cargar() async {
    try {
      final p = await SharedPreferences.getInstance();
      final crudo = p.getString(clave);
      if (crudo != null) {
        final json = jsonDecode(crudo) as Map<String, dynamic>;
        _semana = json['semana'] as String?;
        _ids = [for (final id in (json['ids'] as List? ?? const [])) id as String];
        _elegidas = [for (final e in (json['elegidas'] as List? ?? const [])) e as int];
      }
    } catch (_) {
      // Sin disco o con algo ilegible: como si no se hubiera abierto.
    }
    _cargado = true;
    if (_vivo) notifyListeners();
  }

  /// Apunta el de esta semana como hecho.
  Future<void> guardar({required List<String> ids, required List<int> elegidas}) async {
    _semana = semanaActual;
    _ids = List.unmodifiable(ids);
    _elegidas = List.unmodifiable(elegidas);
    if (_vivo) notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(clave, jsonEncode({'semana': _semana, 'ids': ids, 'elegidas': elegidas}));
    } catch (_) {
      // Sin disco, vale para esta sesión.
    }
  }

  /// Para que la portada se vuelva a mirar (al cambiar de semana con la app abierta).
  void revisar() {
    if (_vivo) notifyListeners();
  }

  @override
  void dispose() {
    _vivo = false;
    super.dispose();
  }
}
