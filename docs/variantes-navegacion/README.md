# Tres variantes de navegación

Rama `variantes-navegacion` (worktree `mirdailyapp\variantes-navegacion`, sale de `v7` en `4cb5d20`).
Una sola APK («MIRDaily variantes», `com.mirdaily.app.variantes`) con tres arquitecturas de
navegación completas que se cambian en caliente. El daily (sobre, preguntas, historias y
«¡Daily completado!») es el de siempre, sin tocar, y las tres abren en él.

```
flutter build apk --release --target-platform android-arm64 -t lib/main_variantes.dart --dart-define=BUILD_LABEL=VARIANTES
```

`lib/main.dart` sigue construyendo la app de siempre (`MainNavigation`).

---

## Las tres variantes

| | Paradigma | Estética | Elemento principal (`anclaNavPestanas`) |
|---|---|---|---|
| **A · Cartera** | Tarjetas apiladas que se sacan del montón | Kit sticker evolucionado | El canto de la cartera, abajo |
| **B · Órbita** | Navegación radial por gesto desde un solo botón | Cristal nocturno con profundidad | El orbe, abajo en el centro |
| **C · Hoy** | Paleta de comandos y portada editorial de lo que toca hoy | Editorial suizo: papel, tinta y rojo | La barra «Buscar o ir a…», abajo |

### A · Cartera

La app es una cartera de pegatinas. Cada sección (Daily, Studio, Versus, Panel y Perfil) es una
tarjeta física con borde de tinta y sombra dura. Al abrir, la del daily está fuera, a pantalla
completa, y por abajo asoma el canto del montón con las demás. Tocas un lomo y esa tarjeta sale
del montón mientras la anterior vuelve a él. Si arrastras el canto hacia arriba, se abre la cartera
entera, con todas las tarjetas en cascada y un resumen vivo en cada una.

**Qué la hace distinta.** No hay una barra que cambie de pantalla, sino objetos que se sacan y se
guardan. Además, la cartera abierta es una vista general real de toda la app.

### B · Órbita

Un solo botón, el orbe, lo abre todo. Si lo tocas, las cinco secciones se despliegan en arco sobre
él mientras el fondo se hunde en cristal oscuro. Si arrastras el dedo desde el orbe, sueltas sobre
la sección que quieras. Si te quedas un instante sobre Studio, se abre un segundo arco con las ocho
herramientas, así que cualquier herramienta queda a un solo gesto. Las secciones viven en
profundidad: la que se va retrocede y la nueva llega hacia ti.

**Qué la hace distinta.** Se navega con un gesto que nace siempre del mismo punto, sin pantallas
intermedias. Las secciones no están unas al lado de otras, sino unas delante de otras.

### C · Hoy

Bajo el daily hay una barra «Buscar o ir a…». Si la tocas, se abre una paleta que encuentra
cualquier destino de la app (herramientas, ajustes y acciones como «Crear sala» o «Recordatorio
del daily») con solo escribir dos letras. Si la deslizas hacia arriba, sube «Hoy», una portada de
periódico que se rehace cada día con lo pendiente: el daily, los resúmenes que tocan, las
flashcards de hoy, el simulacro a tu medida, el MedGuess y la racha. Studio, Versus, Panel y Perfil
son capítulos de su índice.

**Qué la hace distinta.** No hay secciones fijas a las que ir. Hay una portada de hoy que propone
y un buscador que llega a todo. «Lo que toca hoy» vive aquí, nunca en el Panel.

---

## Mapas de navegación

### A · Cartera

```mermaid
stateDiagram-v2
    [*] --> Daily: abrir la app
    Daily --> Cartera: arrastrar el canto hacia arriba / tocar el asa
    Daily --> Tarjeta: tocar un lomo del canto
    Cartera --> Tarjeta: tocar una tarjeta
    Cartera --> Daily: tocar la del daily / atrás
    Tarjeta --> Tarjeta: tocar otro lomo
    Tarjeta --> Cartera: atrás / arrastrar la pestaña hacia abajo
    Tarjeta --> Herramienta: tocar una ficha (push)
    Herramienta --> Tarjeta: atrás
    state Tarjeta {
        Studio
        Versus
        Panel
        Perfil
    }
```

### B · Órbita

```mermaid
stateDiagram-v2
    [*] --> Daily: abrir la app
    Daily --> Anillo: tocar el orbe
    Anillo --> Seccion: tocar un satélite
    Anillo --> Herramientas: tocar Studio (segundo arco)
    Daily --> Seccion: arrastrar desde el orbe y soltar
    Daily --> Herramientas: arrastrar hasta Studio y esperar
    Herramientas --> Herramienta: soltar / tocar (push)
    Seccion --> Anillo: tocar el orbe
    Seccion --> Daily: atrás
    Anillo --> [*]: atrás cierra el anillo
    state Seccion {
        Studio
        Versus
        Panel
        Perfil
    }
```

### C · Hoy

```mermaid
stateDiagram-v2
    [*] --> Daily: abrir la app
    Daily --> Paleta: tocar «Buscar o ir a…»
    Daily --> Hoy: deslizar la barra hacia arriba / botón HOY
    Hoy --> Capitulo: índice al pie de la portada
    Paleta --> Capitulo: elegir una sección
    Paleta --> Herramienta: elegir una herramienta o un ajuste (push / hoja)
    Hoy --> Herramienta: tocar una propuesta del día
    Capitulo --> Herramienta: tocar una entrada
    Capitulo --> Hoy: atrás
    Hoy --> Daily: atrás / bajar la portada
    state Capitulo {
        Studio
        Versus
        Panel
        Perfil
    }
```

---

## Cambiar de variante

- Hay una pastilla **A·B·C**, discreta y arrastrable, arriba a la derecha. Su sitio se guarda.
  Tócala para ver las tres letras y pulsa la que quieras.
- También puedes mantener pulsado el elemento principal (el canto, el orbe o la barra).
- O ir a **Perfil → Navegación** en cualquiera de las tres.
- La última variante usada se guarda en `SharedPreferences` (`variantes.ultima`). La primera vez
  es la A.
- Cambiar de variante no cierra la sesión ni reinicia nada. Solo se cambia el armazón que cuelga de
  `StartupGate`, y todos los providers de `MIRDailyApp` siguen siendo los mismos. La variante nueva
  se monta en el daily.

## Inventario: destino → camino en A, B y C

Es la checklist completa de lo que hoy se alcanza desde `MainNavigation`. Cada fila la prueba
`test/variantes/destinos_test.dart`, con toques reales sobre la interfaz de cada variante.

| # | Destino | A · Cartera | B · Órbita | C · Hoy |
|---|---|---|---|---|
| 1 | Sobre del daily (`QuizScreen`) | Al abrir; lomo «Daily» o su tarjeta en la cartera | Al abrir; satélite «Daily» o atrás | Al abrir; atrás desde Hoy |
| 2 | Quiz del daily (`DailyQuizScreen`) | Abrir el sobre (sin cambios) | Igual | Igual |
| 3 | Resultados / historias (`ResultsScreen`) | Al acabar, o «Ver resultados» en «¡Daily completado!» | Igual | Igual; también «Resultados de hoy» en Hoy y en la paleta |
| 4 | «¡Daily completado!» → MedGuess | Botón del daily (sin cambios) | Igual | Igual |
| 5 | Simulacro a tu medida (`abrirSimulacroAMedida`) | Tarjeta Studio → destacado | Studio → tarjeta destacada | Hoy → propuesta; capítulo Studio; paleta |
| 6 | Progreso mensual | Tarjeta Studio | Studio | Capítulo Studio |
| 7 | Aviso de resúmenes | Tarjeta Studio (si hay pendientes) | Studio (si hay) | Hoy (titular) y capítulo Studio |
| 8 | Mazos (`DecksScreen`) | Studio → ficha | Studio → teja; arco de herramientas | Capítulo Studio; paleta |
| 9 | Flashcards (`FlashcardsScreen`) | Studio → ficha | Studio; arco | Hoy (si hay para hoy); Studio; paleta |
| 10 | Simulacros (`SimulacroScreen`) | Studio → ficha | Studio; arco | Studio; paleta |
| 11 | Electros (`ElectrosHubScreen`) | Studio → ficha | Studio; arco | Studio; paleta |
| 12 | Mapas mentales (`MapasScreen`) | Studio → ficha | Studio; arco | Studio; paleta |
| 13 | Resúmenes (`ResumenesScreen`) | Studio → ficha | Studio; arco | Studio; paleta |
| 14 | Biblioteca y guías (`LibraryScreen`) | Studio → ficha | Studio; arco | Studio; paleta |
| 15 | Minijuegos (`MinijuegosScreen`) | Studio → ficha | Studio; arco | Studio; paleta |
| 16 | GramSwipe | Studio → Minijuegos, o ficha directa | Studio → Minijuegos; arco | Paleta «GramSwipe»; Studio |
| 17 | MedGuess | Studio → Minijuegos, o ficha directa | Studio → Minijuegos; arco | Hoy (reto del día); paleta |
| 18 | Versus: crear sala / unirse con código / escanear QR | Tarjeta Versus (boleto) | Sección Versus | Capítulo Versus; paleta («Crear sala», «Unirse») |
| 19 | Enlace de sala entrante (QR / WhatsApp) | Saca la tarjeta Versus y entra solo | Va a Versus y entra solo | Abre el capítulo Versus y entra solo |
| 20 | Panel: progreso, la más fallada, esfuerzo, mapa de calor, puntos débiles (`PanelSection`) | Tarjeta Panel | Sección Panel | Capítulo Panel (Datos); paleta |
| 21 | Escaparate Premium «Próximamente» | Perfil → «Hazte PRO» | Perfil → «Hazte PRO» | Capítulo Perfil; paleta |
| 22 | Carné (`ProfileCard`), racha, récord y dailys | Tarjeta Perfil | Sección Perfil | Capítulo Perfil |
| 23 | Anillo de nivel y nivel (`AnilloNivel`, `ProgressSection`) | Lomo de Perfil y tarjeta Perfil | Alrededor del orbe y en Perfil | Avatar de la barra y capítulo Perfil |
| 24 | Editar avatar | Perfil → Cuenta | Perfil | Perfil; paleta |
| 25 | Editar tus datos (`showProfileEditor`) | Perfil → Cuenta, o tocar la bio del carné | Perfil | Perfil; paleta |
| 26 | Campos del carné | Tocar el carné | Tocar el carné | Tocar el carné |
| 27 | Rehacer el perfil (`OnboardingScreen`) | Perfil → Cuenta | Perfil | Perfil; paleta |
| 28 | Créditos de IA (`CreditosScreen`) | Perfil → Cuenta | Perfil | Perfil; paleta |
| 29 | Inbox (`AvisosScreen`) y globo | Perfil → Cuenta; globo en el lomo de Perfil | Perfil; globo en el orbe | Globo en la barra (abre Inbox); paleta |
| 30 | Ayuda (FAQ) | Perfil → Cuenta (hoy no hace nada en la app real; aquí avisa «próximamente») | Igual | Igual |
| 31 | Notificaciones (recordatorio del daily) | Perfil → Preferencias | Perfil | Perfil; paleta |
| 32 | Privacidad y eliminar cuenta (`openPrivacySheet`) | Perfil → Preferencias | Perfil | Perfil; paleta |
| 33 | Barra de navegación → **Navegación (variante A·B·C)** | Perfil → Preferencias | Perfil | Perfil; paleta |
| 34 | Tutoriales (interruptor y volver a verlos) | Perfil → Preferencias | Perfil | Perfil; paleta |
| 35 | Novedades (sello del build) | Perfil → Preferencias | Perfil | Perfil; paleta |
| 36 | Apertura del sobre | Perfil → Jugabilidad | Perfil | Perfil; paleta |
| 37 | Música de fondo y volumen | Perfil → Sonido | Perfil | Perfil; paleta |
| 38 | Música de la pantalla de carga | Perfil → Sonido | Perfil | Perfil; paleta |
| 39 | Simular metas cumplidas (solo con el sello visible) | Perfil → Pruebas | Perfil | Perfil; paleta |
| 40 | Cerrar sesión | Perfil, al pie | Perfil, al pie | Perfil, al pie; paleta |

**Contratos que se mantienen en las tres** (en `lib/variantes/comun/`):

- `QuizScreen(onPackStateChanged:, isVisible:, justOnboarded:)` y `isVisible` solo es verdadero
  con el daily a la vista. Ningún gesto de navegación nace en la zona del sobre: los tres elementos
  principales están en el borde de abajo, por debajo de la leyenda de siglas, que deja 104 px.
- `justOnboarded`. La entrada marcada y lenta del sobre y del elemento principal se hace solo esa
  vez.
- `pestanaPedida`. Cada variante traduce `studio`, `versus`, `quiz`, `premium` y `perfil` a su
  destino. `premium` lleva al Panel.
- Tutoriales. `anclaNavPestanas` está en el elemento principal de cada variante, y
  `anclaStudioSimulacro`, `anclaStudioMazos`, `anclaStudioFlashcards` y `anclaStudioSimulacros`, con
  `TutorialListo(tutorialStudio)`, en cada portada de Studio.
- `PopScope`. Con un tutorial o una celebración encima, el atrás no cierra la app. Con un tutorial
  abierto, lo salta. Fuera de eso, el atrás sube un nivel dentro de la variante y solo en el daily
  deja salir.
- Avisos. El contador se refresca al volver a la app y el globo se ve siempre en el elemento
  principal.
- Primer arranque. Se sigue haciendo la pregunta de los recordatorios del daily, una sola vez por
  arranque aunque cambies de variante.
- Rendimiento. Lo que no se ve lleva `TickerMode` apagado. Las secciones se montan la primera vez
  que se ven y luego se conservan. Ningún gesto reconstruye las pantallas: las animaciones mueven
  hijos ya construidos. El Panel no pide nada hasta que se ve.
- Tablet y horizontal. A pone el canto en vertical a la izquierda. B mantiene el orbe y limita el
  radio del arco. C centra la barra y pone Hoy a dos columnas.
- Enlaces de sala de Versus. Antes, la pestaña Versus vivía montada al lado del daily y consumía el
  enlace. Ahora lo escucha el armazón común y lleva a Versus en cualquier variante.

**Textos de los tutoriales que no casan del todo** (no se han tocado los guiones):

- `daily.v2`, cierre: «En la barra está todo lo demás. Según vayas entrando en cada pestaña…». En A
  señala el canto de la cartera, en B el orbe y en C la barra de búsqueda. En C casa bien, pero en A
  y B no hay barra ni pestañas.
- `daily.v2`, despedida: «…enciéndeme en tu Perfil, en Preferencias». En las tres variantes el
  interruptor está en Perfil, en la sección de preferencias, así que casa.

## Librerías

| Paquete | Para qué | Por qué |
|---|---|---|
| `animations` 2.x (Flutter team) | `SharedAxisTransition` en Z de B (secciones en profundidad), `FadeThroughTransition` al cambiar de variante | Es Dart puro, sin código nativo, y hace transiciones Material con sentido espacial. Además ya estaba en la caché de pub |

El resto sale del propio Flutter: `SpringSimulation` para los muelles de A, `BackdropFilter` para
el cristal de B, `Transform` 3D para la profundidad, y `HapticFeedback`. No se ha añadido ninguna
fuente: las tres usan Lexend, que ya viene empaquetada. La C consigue el aire editorial con
tamaños, pesos, versalitas, filetes y numeración, no con una fuente nueva. No se descarga nada en
tiempo de ejecución.

## Cambios en ficheros existentes

| Fichero | Cambio | Por qué |
|---|---|---|
| `lib/main.dart` | Parámetro opcional `armazon` en `MIRDailyApp` y `StartupGate`, que llega a `_OnboardingGate`. Si es `null`, se monta `MainNavigation` como siempre | Es la única forma de montar otro armazón detrás del login, la carga y el onboarding sin duplicar `StartupGate`. Con el valor por defecto, la app de siempre no cambia |
| `pubspec.yaml` | Dependencia `animations` | Transiciones de B y del cambio de variante |
| `android/app/build.gradle.kts` | `applicationIdSuffix = ".variantes"` y `manifestPlaceholders["appLabel"] = "MIRDaily variantes"` | Para que conviva con «MIRDaily» y con «MIRDaily nueva» |
| `android/app/src/main/AndroidManifest.xml` | `android:label="${appLabel}"` | Lo mismo |

No se ha tocado nada más de `lib/`. El daily (`lib/features/quiz`, `lib/features/daily` y
`lib/features/results`), el kit sticker (`lib/shared/sticker`) y el tema (`lib/core/theme`) están
intactos: `git diff --stat v7 -- …` sale vacío. B y C llevan su propio `Theme` envolviendo sus
superficies, y el daily conserva el de la app.

## Estructura

```
lib/main_variantes.dart              punto de entrada de la APK de variantes
lib/variantes/
  comun/                             armazón común, contratos, destinos, ajustes, Versus, selector
  a_cartera/                         variante A
  b_orbita/                          variante B
  c_hoy/                             variante C
test/variantes/                      tests (dobles sin red) y capturas
docs/variantes-navegacion/capturas/  capturas generadas por los tests
```

## Capturas

Las capturas las generan los tests de captura (`test/variantes/capturas_test.dart`) a 390×844 y se
guardan en `capturas/`. En cada variante hay seis: inicio, salida del daily, portada de Studio,
Panel, Perfil y una herramienta abierta.

(Se completa al final con las imágenes.)
