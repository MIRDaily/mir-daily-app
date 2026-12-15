import 'package:flutter/material.dart';

import '../../core/responsive/content_shell.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/animaciones/apreton_versus.dart';
import '../../shared/animaciones/doctor_tecleando.dart';
import '../../shared/animaciones/hoja_simulacro.dart';
import '../../shared/animaciones/pantalla_de_carga.dart';
import '../../shared/sticker/sticker.dart';
import 'salida_versus_demo.dart';

/// PRUEBA: escaparate de las animaciones dibujadas en código, para verlas en
/// el teléfono antes de decidir dónde van. Se entra desde Perfil → Preferencias.
/// Quitar la entrada del perfil antes de publicar.
class AnimacionesScreen extends StatefulWidget {
  const AnimacionesScreen({super.key});

  @override
  State<AnimacionesScreen> createState() => _AnimacionesScreenState();
}

class _AnimacionesScreenState extends State<AnimacionesScreen> {
  double _velocidad = 1;
  bool _fondo = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text('Animaciones (prueba)', style: TextStyle(color: kInk, fontWeight: FontWeight.w900)),
      ),
      body: SafeArea(
        child: BodyConstraint(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            children: [
              const SectionLabel('Carga del simulacro'),
              StickerCard(
                padding: const EdgeInsets.all(12),
                child: HojaSimulacro(fondo: _fondo, velocidad: _velocidad),
              ),
              const SizedBox(height: 12),
              // La de verdad solo sale si generar tarda más de un cuarto de
              // segundo; aquí se ve entera y sin prisa.
              GhostButton(
                label: 'Ver la pantalla de carga',
                icon: Icons.fullscreen_rounded,
                expand: true,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      backgroundColor: AppColors.background,
                      appBar: AppBar(
                        backgroundColor: AppColors.background,
                        surfaceTintColor: Colors.transparent,
                        title: const Text('Simulacro'),
                      ),
                      body: const PantallaDeCarga(
                        animacion: HojaSimulacro(),
                        titulo: 'Preparando tu simulacro',
                        detalle: '210 preguntas de 27 asignaturas',
                        fondo: AppColors.background,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 30),
              const SectionLabel('Salida del Versus clásico'),
              GhostButton(
                label: 'Ver la salida (en bucle)',
                icon: Icons.sports_score_rounded,
                expand: true,
                onPressed: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SalidaVersusDemo())),
              ),
              const SizedBox(height: 30),
              const SectionLabel('Apretón de Versus'),
              StickerCard(
                padding: EdgeInsets.zero,
                background: const Color(0xFF141A48),
                child: ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(22)),
                  child: ApretonVersus(velocidad: _velocidad),
                ),
              ),
              const SizedBox(height: 30),
              const SectionLabel('Doctor tecleando'),
              StickerCard(
                padding: const EdgeInsets.all(12),
                child: DoctorTecleando(fondo: _fondo, velocidad: _velocidad),
              ),
              const SizedBox(height: 16),
              // En dos filas: en un móvil de 360 px las tres velocidades y el
              // interruptor no caben juntos.
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final v in [0.5, 1.0, 1.5])
                    ChoiceChip(
                      label: Text('${v == 1 ? '1' : v.toString().replaceAll('.', ',')}×'),
                      selected: _velocidad == v,
                      onSelected: (_) => setState(() => _velocidad = v),
                      selectedColor: tinted(kAccent, 0.5),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: kInk, width: 1.5),
                      labelStyle: const TextStyle(color: kInk, fontWeight: FontWeight.w700),
                      showCheckmark: false,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(child: Text('Fondo', style: TextStyle(color: kInk, fontWeight: FontWeight.w700))),
                  InkSwitch(value: _fondo, onChanged: (v) => setState(() => _fondo = v)),
                ],
              ),
              const SizedBox(height: 30),
              const SectionLabel('En una carga'),
              const StickerCard(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 22),
                child: Column(
                  children: [
                    SizedBox(width: 200, child: DoctorTecleando(fondo: false)),
                    SizedBox(height: 10),
                    Text('Preparando tus flashcards…',
                        style: TextStyle(color: kInk, fontSize: 17, fontWeight: FontWeight.w900)),
                    SizedBox(height: 4),
                    Text('El doctor está pasando a limpio tus apuntes',
                        textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                  ],
                ),
              ),
              const SizedBox(height: 30),
              const SectionLabel('En una fila'),
              const StickerCard(
                padding: EdgeInsets.all(12),
                child: Row(
                  children: [
                    SizedBox(width: 96, child: DoctorTecleando(fondo: false)),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Generando resumen',
                              style: TextStyle(color: kInk, fontSize: 15, fontWeight: FontWeight.w800)),
                          SizedBox(height: 2),
                          Text('Tema 4 · Cardiología', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
