import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/models.dart' show ActivityHeatmap;
import '../../../core/models/progress.dart';
import '../../../core/models/progreso_semana.dart' show numeroEs;
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/progress_provider.dart';
import '../../../core/services/avisos_service.dart';
import '../../../core/theme/levels.dart';
import '../../../features/profile/screens/avisos_screen.dart';
import '../../../features/profile/screens/creditos_screen.dart';
import '../../../features/profile/widgets/progress_section.dart';
import '../../comun/ajustes.dart';
import '../../comun/destinos.dart' show rectDe;
import '../ruta_seda.dart';
import '../tema_seda.dart';
import 'carne_3d_seda.dart';
import 'piezas_perfil_seda.dart';

// Perfil de la D · Retrato.
//
// La persona primero, como la cabecera de un perfil de Material 3: el avatar dentro del aro ondulado
// de su nivel (la parte hecha ondea, despacio), el nombre, el usuario y el rango. Debajo, dos botones
// (editar y el carné), lo que dicen tus días (racha, récord, dailys y los últimos 30 en barras), el
// nivel con su barra ondulada, cuatro accesos directos y los ajustes en tarjetas, con la tinta coral
// de la marca en los iconos y en los rótulos. Todo en una sola lista, que se lee de arriba abajo.

/// Lo que en el Retrato tiene su propio botón y por eso no se repite en las listas.
const Set<String> _conBoton = {'datos', 'inbox', 'creditos', 'notificaciones', 'ayuda'};

class PerfilRetratoSeda extends StatelessWidget {
  const PerfilRetratoSeda({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider<PerfilVivo>(
        create: (ctx) => PerfilVivo(ctx)..cargarTrasElFotograma(),
        child: const _Retrato(),
      );
}

class _Retrato extends StatelessWidget {
  const _Retrato();

  @override
  Widget build(BuildContext context) {
    final vivo = context.watch<PerfilVivo>();
    final progreso = context.watch<ProgressProvider?>()?.progress;
    final grupos = gruposPerfilSeda(context, fuera: _conBoton);
    var orden = 0;
    Widget entra(Widget hijo) => AparicionSeda(orden: orden++, child: hijo);

    return PaginaSeda(
      titulo: 'Perfil',
      cabecera: _Cabecera(progreso: progreso),
      recargar: vivo.cargar,
      hijos: [
        entra(_Botones(vivo: vivo)),
        const SizedBox(height: 16),
        entra(_Dias(heatmap: vivo.heatmap)),
        const SizedBox(height: 12),
        entra(_Nivel(progreso: progreso, vivo: vivo)),
        const SizedBox(height: 12),
        entra(const _Accesos()),
        const SizedBox(height: 12),
        entra(const BandaProSeda()),
        for (final g in grupos)
          entra(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _Rotulo(g.titulo),
            TarjetaAjustesSeda(ajustes: g.ajustes),
          ])),
        const SizedBox(height: 28),
        const BotonSalirSeda(),
        const PieSeda(),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Cabecera
// -----------------------------------------------------------------------------

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.progreso});

  final UserProgress? progreso;

  @override
  Widget build(BuildContext context) {
    final perfil = context.watch<AuthProvider>().profile;
    final usuario = perfil?.username;
    final p = progreso;
    final bio = (perfil?.bio ?? '').trim();

    final avatar = Pulsable(
      key: const ValueKey('d.avatar'),
      onTap: () => abrirSelectorAvatar(context),
      child: AroOndulado(
        lado: 116,
        fraccion: p == null ? 0 : (p.esTope ? 1 : p.fraccionNivel),
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(shape: BoxShape.circle, color: kAcentoSuaveSeda, boxShadow: sombraSeda(0.8)),
            child: ClipOval(child: imagenAvatar(perfil?.avatarId ?? 1)),
          ),
          if (p != null)
            Positioned(
              bottom: -15,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
                decoration: BoxDecoration(
                  gradient: kDegradadoCoral,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: kFondoSeda, width: 2.2),
                ),
                child: Text('${p.level}',
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, height: 1.2)),
              ),
            ),
        ]),
      ),
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        avatar,
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(
              perfil?.fullName ?? 'Tu perfil',
              maxLines: 2,
              style: const TextStyle(color: kTintaSeda, fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: -0.7, height: 1.12),
            ),
            if (usuario != null && usuario.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text('@$usuario', maxLines: 1, style: const TextStyle(color: kGrisSeda, fontSize: 14)),
            ],
            if (p != null) ...[
              const SizedBox(height: 10),
              _Rango(nivel: p.level),
            ],
          ]),
        ),
      ]),
      if (bio.isNotEmpty) ...[
        const SizedBox(height: 18),
        GestureDetector(
          onTap: () => abrirEditorDatos(context),
          child: Text(
            bio,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFF57524E), fontSize: 14, height: 1.45),
          ),
        ),
      ],
    ]);
  }
}

/// El rango, en una pastilla con su color.
class _Rango extends StatelessWidget {
  const _Rango({required this.nivel});

  final int nivel;

  @override
  Widget build(BuildContext context) {
    final rango = rankForLevel(nivel);
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 5, 11, 5),
      decoration: BoxDecoration(
        color: kSuperficieSeda,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: kLineaSeda),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: rango.color, shape: BoxShape.circle)),
        const SizedBox(width: 7),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text('Nivel $nivel · ${rango.name}',
                style: const TextStyle(color: kTintaSeda, fontSize: 12.5, fontWeight: FontWeight.w500)),
          ),
        ),
      ]),
    );
  }
}

// -----------------------------------------------------------------------------
// Botones: editar y el carné
// -----------------------------------------------------------------------------

class _Botones extends StatelessWidget {
  const _Botones({required this.vivo});

  final PerfilVivo vivo;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: _Pildora(
            key: const ValueKey('ajuste.datos'),
            icono: Icons.edit_outlined,
            texto: 'Editar perfil',
            tonal: true,
            onTap: () => abrirEditorDatos(context),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Pildora(
            key: const ValueKey('d.carne'),
            icono: Icons.badge_outlined,
            texto: 'Tu carné',
            onTap: () => abrirCarne3D(context, vivo),
          ),
        ),
      ]);
}

/// Un botón de Material 3 en píldora: tonal (coral suave) o de contorno.
class _Pildora extends StatelessWidget {
  const _Pildora({super.key, required this.icono, required this.texto, required this.onTap, this.tonal = false});

  final IconData icono;
  final String texto;
  final VoidCallback onTap;
  final bool tonal;

  @override
  Widget build(BuildContext context) {
    final color = tonal ? kAcentoProfundoSeda : kTintaSeda;
    return Pulsable(
      onTap: onTap,
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          color: tonal ? kAcentoSuaveSeda : kSuperficieSeda,
          borderRadius: BorderRadius.circular(99),
          border: tonal ? null : Border.all(color: const Color(0xFFE8DDD9)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icono, size: 18, color: color),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(texto, maxLines: 1, style: TextStyle(color: color, fontSize: 14.5, fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Tus días
// -----------------------------------------------------------------------------

class _Dias extends StatelessWidget {
  const _Dias({required this.heatmap});

  final ActivityHeatmap? heatmap;

  @override
  Widget build(BuildContext context) {
    final cifras = cifrasDe(heatmap);
    final niveles = nivelesUltimosDias(heatmap);
    final activos = niveles.where((n) => n > 0).length;
    return SuperficieSeda(
      radio: 24,
      padding: const EdgeInsets.fromLTRB(8, 18, 8, 16),
      child: Column(children: [
        IntrinsicHeight(
          child: Row(children: [
            Expanded(child: _Cifra(icono: Icons.local_fire_department_rounded, valor: cifras.racha, texto: 'Racha')),
            const VerticalDivider(width: 1, thickness: 1, color: kLineaSeda, indent: 6, endIndent: 6),
            Expanded(child: _Cifra(icono: Icons.emoji_events_outlined, valor: cifras.record, texto: 'Récord')),
            const VerticalDivider(width: 1, thickness: 1, color: kLineaSeda, indent: 6, endIndent: 6),
            Expanded(child: _Cifra(icono: Icons.mail_outline_rounded, valor: cifras.dailys, texto: 'Dailys')),
          ]),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Column(children: [
            Row(children: [
              const Text('Tus últimos 30 días', style: TextStyle(color: kGrisSeda, fontSize: 12.5)),
              const Spacer(),
              Text(activos == 1 ? '1 día con actividad' : '$activos días con actividad',
                  style: const TextStyle(color: kGrisSeda, fontSize: 12.5)),
            ]),
            const SizedBox(height: 10),
            TiraActividad(niveles: niveles),
          ]),
        ),
      ]),
    );
  }
}

class _Cifra extends StatelessWidget {
  const _Cifra({required this.icono, required this.valor, required this.texto});

  final IconData icono;
  final int valor;
  final String texto;

  @override
  Widget build(BuildContext context) => Column(children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icono, size: 17, color: kAcentoOscuroSeda),
          const SizedBox(width: 5),
          CifraSeda(valor,
              estilo: const TextStyle(color: kTintaSeda, fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: -0.6, height: 1.1)),
        ]),
        const SizedBox(height: 3),
        Text(texto, style: const TextStyle(color: kGrisSeda, fontSize: 12)),
      ]);
}

// -----------------------------------------------------------------------------
// El nivel
// -----------------------------------------------------------------------------

class _Nivel extends StatelessWidget {
  const _Nivel({required this.progreso, required this.vivo});

  final UserProgress? progreso;
  final PerfilVivo vivo;

  @override
  Widget build(BuildContext context) {
    final p = progreso;
    final rango = p == null ? null : rankForLevel(p.level);
    return Pulsable(
      key: const ValueKey('d.progreso'),
      onTap: () => hojaPerfilSeda(context, vivo, const SingleChildScrollView(child: ProgressSection())),
      child: SuperficieSeda(
        radio: 24,
        padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Tu progreso', style: TextStyle(color: kGrisSeda, fontSize: 12.5)),
                const SizedBox(height: 2),
                Text(rango?.name ?? 'Nivel y desafíos',
                    style: const TextStyle(color: kTintaSeda, fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: -0.3)),
              ]),
            ),
            if (p != null && p.xpTodayTotal > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: kAcentoSuaveSeda, borderRadius: BorderRadius.circular(99)),
                child: Text('+${numeroEs(p.xpTodayTotal)} XP hoy',
                    style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            const SizedBox(width: 2),
            const Icon(Icons.chevron_right_rounded, color: kGrisClaroSeda, size: 22),
          ]),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: BarraOndulada(fraccion: p == null ? 0 : (p.esTope ? 1 : p.fraccionNivel)),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Row(children: [
              Text(
                p == null ? 'XP' : '${numeroEs(p.xpIntoLevel)} / ${numeroEs(p.xpForNext)} XP',
                style: const TextStyle(color: kGrisSeda, fontSize: 12.5),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      p == null ? '' : (p.esTope ? 'Nivel máximo' : 'Nivel ${p.level + 1} en ${numeroEs(p.xpRestante)} XP'),
                      style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 12.5, fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Accesos directos
// -----------------------------------------------------------------------------

class _Accesos extends StatelessWidget {
  const _Accesos();

  @override
  Widget build(BuildContext context) {
    int noLeidas;
    try {
      noLeidas = Provider.of<Avisos?>(context)?.noLeidas ?? 0;
    } on ProviderNotFoundException {
      noLeidas = 0;
    }
    return SuperficieSeda(
      radio: 24,
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: _Acceso(
            key: const ValueKey('ajuste.inbox'),
            icono: Icons.inbox_outlined,
            texto: 'Inbox',
            globo: noLeidas,
            alTocar: (ctx) => abrirEnSeda(ctx, const AvisosScreen(), desde: rectDe(ctx), radio: 18),
          ),
        ),
        Expanded(
          child: _Acceso(
            key: const ValueKey('ajuste.creditos'),
            icono: Icons.bolt_outlined,
            texto: 'Créditos IA',
            alTocar: (ctx) => abrirEnSeda(ctx, const CreditosScreen(), desde: rectDe(ctx), radio: 18),
          ),
        ),
        const Expanded(
          child: _Acceso(
            key: ValueKey('ajuste.notificaciones'),
            icono: Icons.notifications_none_rounded,
            texto: 'Recordatorio',
            alTocar: abrirNotificaciones,
          ),
        ),
        const Expanded(
          child: _Acceso(
            key: ValueKey('ajuste.ayuda'),
            icono: Icons.help_outline_rounded,
            texto: 'Ayuda',
            alTocar: abrirAyuda,
          ),
        ),
      ]),
    );
  }
}

class _Acceso extends StatelessWidget {
  const _Acceso({super.key, required this.icono, required this.texto, required this.alTocar, this.globo = 0});

  final IconData icono;
  final String texto;
  final int globo;
  final void Function(BuildContext) alTocar;

  @override
  Widget build(BuildContext context) {
    return Pulsable(
      onTap: () => alTocar(context),
      escala: 0.92,
      child: Column(children: [
        Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: kAcentoSuaveSeda, borderRadius: BorderRadius.circular(18)),
            child: Icon(icono, size: 25, color: kAcentoProfundoSeda),
          ),
          if (globo > 0) Positioned(top: -6, right: -8, child: GloboSeda(n: globo)),
        ]),
        const SizedBox(height: 8),
        // Con aire a los lados: en un móvil estrecho, la etiqueta se encoge antes de tocar a la vecina.
        Container(
          height: 18,
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(texto, maxLines: 1, style: const TextStyle(color: kTintaSeda, fontSize: 12.5, fontWeight: FontWeight.w500)),
          ),
        ),
      ]),
    );
  }
}

// -----------------------------------------------------------------------------
// Rótulos
// -----------------------------------------------------------------------------

/// El rótulo de un grupo, en el coral de la marca (los subtítulos de lista de Material 3 van en el
/// color principal).
class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 26, 8, 10),
        child: Text(texto,
            style: const TextStyle(color: kAcentoProfundoSeda, fontSize: 13.5, fontWeight: FontWeight.w600, letterSpacing: 0.1)),
      );
}
