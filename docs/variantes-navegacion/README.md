# Tres variantes de navegación

Rama `variantes-navegacion` (worktree `mirdailyapp\variantes-navegacion`, sale de `v7` en `4cb5d20`).
Una sola APK («MIRDaily variantes», `com.mirdaily.app.variantes`) con tres arquitecturas de
navegación completas que se cambian en caliente. El daily (sobre, preguntas, historias y
«¡Daily completado!») es el de siempre, sin tocar, y las tres abren en él.

Hay cuatro sabores de Android (`--flavor`). Cada uno es una app distinta, así que pueden estar
instaladas todas a la vez:

| Sabor | App (nombre bajo el icono) | Id | Qué es |
|---|---|---|---|
| `todas` | MIRDaily variantes | `com.mirdaily.app.variantes` | Las tres, con la pastilla A·B·C |
| `cartera` | Cartera | `com.mirdaily.app.cartera` | Solo la A |
| `orbita` | Órbita | `com.mirdaily.app.orbita` | Solo la B |
| `hoy` | Hoy | `com.mirdaily.app.hoy` | Solo la C |
| `seda` | Mirdaily Seda | `com.mirdaily.app.seda` | Solo la D |

```
flutter build apk --release --target-platform android-arm64 -t lib/main_variantes.dart --flavor todas --dart-define=BUILD_LABEL=VARIANTES
flutter build apk --release --target-platform android-arm64 -t lib/main_variantes.dart --flavor cartera --dart-define=BUILD_LABEL=CARTERA
```

Las APK quedan en `apk/MIRDaily-<sabor>.apk` (la carpeta está en `.gitignore`). En las apps de una
sola variante no hay pastilla, y Perfil → Navegación explica que las otras son apps aparte. Cada app
tiene su propia sesión (hay que iniciar sesión en cada una), pero la cuenta, el daily y los datos
son los mismos. Con sabores, `flutter build`/`run` en este worktree necesitan `--flavor`.
`lib/main.dart` sigue construyendo la app de siempre (`MainNavigation`).

---

## Las variantes

| | Paradigma | Estética | Elemento principal (`anclaNavPestanas`) |
|---|---|---|---|
| **A · Cartera** | Tarjetas apiladas que se sacan del montón | Kit sticker evolucionado | El canto de la cartera, abajo |
| **B · Órbita** | Navegación radial por gesto desde un solo botón | Cristal nocturno con profundidad | El orbe, abajo en el centro |
| **C · Hoy** | Paleta de comandos y portada editorial de lo que toca hoy | Editorial suizo: papel, tinta y rojo | La barra «Buscar o ir a…», abajo |
| **D · Seda** | Lo de siempre (secciones a los lados, una barra abajo) llevado al detalle | Premium y minimalista: blanco cálido, tinta y un acento | La isla de cristal, abajo |

### A · Cartera

La app es una cartera de pegatinas. Cada sección (Daily, Studio, Versus, Panel y Perfil) es una
tarjeta física con borde de tinta y sombra dura. Al abrir, la del daily está fuera, a pantalla
completa, y por abajo asoma el canto del montón con las demás. Tocas un lomo y esa tarjeta crece
desde él, mientras la anterior vuelve a su sitio. Arrastrar el canto hacia arriba (o tirar hacia
abajo de la pestaña de una tarjeta) abre la cartera entera: las cinco en cascada, con un resumen
vivo en cada una. Todo sigue al dedo con un muelle.

**Qué la hace distinta.** No hay una barra que cambie de pantalla: hay objetos que se sacan y se
guardan. La cartera abierta es una vista general real de toda la app.

| Inicio | Salida del daily | Studio | Panel | Perfil | Herramienta |
|---|---|---|---|---|---|
| ![](capturas/A_1_inicio.png) | ![](capturas/A_2_salida_cartera.png) | ![](capturas/A_3_studio.png) | ![](capturas/A_4_panel.png) | ![](capturas/A_5_perfil.png) | ![](capturas/A_6_herramienta.png) |

### B · Órbita

Un solo botón, el orbe (con el aro del nivel y el globo de avisos), lo abre todo. Si lo tocas, las
cinco secciones se despliegan en arco sobre él mientras el fondo se hunde en cristal oscuro. Si
arrastras el dedo desde el orbe, sueltas sobre la sección que quieras. Si te quedas un instante
sobre Studio, se abre un segundo arco con las ocho herramientas (cinco fuera y tres dentro), así
que cualquier herramienta queda a un solo gesto, también desde el daily. Las secciones viven en
profundidad: la que se va retrocede y la nueva llega hacia ti. Lo que viene del mundo de papel (el
Panel, el carné, el progreso) entra como una «ventana encendida» en la noche.

**Qué la hace distinta.** Se navega con un gesto que nace siempre del mismo punto, sin pantallas
intermedias. Las secciones no están unas al lado de otras, sino unas delante de otras.

| Inicio | Salida del daily | Arco de herramientas | Studio | Panel | Perfil | Herramienta |
|---|---|---|---|---|---|---|
| ![](capturas/B_1_inicio.png) | ![](capturas/B_2_salida_anillo.png) | ![](capturas/B_2b_arco_herramientas.png) | ![](capturas/B_3_studio.png) | ![](capturas/B_4_panel.png) | ![](capturas/B_5_perfil.png) | ![](capturas/B_6_herramienta.png) |

### C · Hoy

Bajo el daily hay una barra: a la izquierda HOY (con el día del mes), en medio «Buscar o ir a…» y a
la derecha tu avatar con el nivel y los avisos. Si tocas el buscador, se abre una paleta que
encuentra cualquier destino de la app (herramientas, ajustes y acciones como «Crear sala de
Versus» o «Notificaciones») con dos letras y sin tildes. Si deslizas la barra hacia arriba o
tocas HOY, sube «Hoy», una portada de periódico que se rehace cada día con lo pendiente: el
titular del daily, los resúmenes que tocan, las flashcards para hoy, el simulacro a tu medida y
el MedGuess. Studio, Versus, Panel y Perfil son capítulos del índice y se apilan como páginas.

**Qué la hace distinta.** No hay secciones fijas a las que ir. Hay una portada de hoy que propone y
un buscador que llega a todo. «Lo que toca hoy» vive aquí, nunca en el Panel.

| Inicio | Salida del daily | Paleta | Studio | Panel | Perfil | Herramienta |
|---|---|---|---|---|---|---|
| ![](capturas/C_1_inicio.png) | ![](capturas/C_2_salida_hoy.png) | ![](capturas/C_2b_paleta.png) | ![](capturas/C_3_studio.png) | ![](capturas/C_4_panel.png) | ![](capturas/C_5_perfil.png) | ![](capturas/C_6_herramienta.png) |

### D · Seda (añadida el 24/11/2026)

Ninguna de las tres convenció. La petición fue algo «mucho más premium, minimalista y elegante, muy
dinámico e intuitivo», con una animación «muy pulida» y que diera feedback. La D no inventa un
paradigma raro: parte del gesto que ya se conoce (secciones a los lados y una barra abajo) y lo
lleva al detalle.

- **La isla.** Una barra flotante de cristal claro con cinco iconos, sin rótulos. Bajo el activo va
  una lente blanca que viaja como un líquido: el borde que va delante corre y el de detrás llega
  después, así que se estira y se recoge. Si deslizas el dedo por la isla, la lente lo sigue,
  agranda el icono que tiene debajo, sacude con un toque háptico cada vez que pasa a otro y muestra
  su nombre encima; al soltar, se asienta con un muelle y te lleva allí.
- **Pulsación larga = atajos.** Mantener pulsado un icono despliega sus atajos sobre la isla (en
  Studio, las herramientas; en Versus, crear sala, unirse o escanear; en Perfil, Inbox,
  Notificaciones y Créditos), y se elige arrastrando y soltando sin levantar el dedo.
- **Las secciones están a los lados**, como siempre, y se pasan también deslizando la pantalla. Lo
  que se va se queda detrás: retrocede, se encoge un poco y se oscurece, mientras lo que llega pasa
  por encima. Un salto de varias secciones se hace en una sola página, sin barrido.
- **Al leer, la isla se recoge** en una píldora con el icono activo, y vuelve al subir o al tocarla.
- **Títulos grandes** que, al hacer scroll, se convierten en una barra compacta translúcida.
- **Herramientas que crecen desde su tarjeta.** Todo lo que se pulsa se hunde con un muelle y vibra
  suave.
- **Detalles.** El código de Versus va en seis casillas que saltan al escribir, se envía solo al
  completar el sexto carácter y tiembla si el código no vale. Los ajustes van en grupos de esquinas
  redondeadas, al estilo de los del sistema.
- **Estética.** Blanco cálido, tinta casi negra, un solo acento (el coral de la marca, en la lente y
  en los detalles) y Lexend con aire. El daily sigue igual: la isla flota sobre su papel, que es
  primo del blanco de la D.

- **Textos al grano** (25/11/2026). Ningún texto de la D se corta con «…»: cada tarjeta de Studio
  dice en una línea lo que es («Exámenes a tu medida», «Párrafos con huecos»…), el aviso de
  resúmenes es «4 párrafos por repasar · 3 de repaso · 1 nuevo» y los ajustes solo llevan detalle
  cuando aporta algo (un estado o lo que hay dentro).
- **Pantalla de carga propia** (`carga_seda.dart`, 25/11/2026). La misma precarga, la misma música
  y el mismo «Continuar» que la de siempre, con la estética de la D: una aurora coral que respira
  despacio, las partículas de la marca a media opacidad, el logo flotando sobre un halo y una frase
  corta que cambia. La barra de progreso, al acabar, se convierte en el botón coral; al pulsarlo,
  la interfaz se funde y el logo se acerca y se desenfoca antes de abrir el daily. Las otras tres
  variantes y la app de siempre siguen con `LoadingScreen`.

**Qué la hace distinta.** Es la que menos hay que aprender (se usa como la barra de siempre) y la
que más responde: cada toque, arrastre y cambio tiene movimiento físico y háptica.

Elemento principal (`anclaNavPestanas`): la isla. App aparte: «Mirdaily Seda» (`--flavor seda`,
`com.mirdaily.app.seda`).

| Carga | Carga, lista | Inicio | Arrastre por la isla | Atajos (pulsación larga) | Studio | Panel | Perfil | Herramienta |
|---|---|---|---|---|---|---|---|---|
| ![](capturas/D_0_carga.png) | ![](capturas/D_0b_carga_lista.png) | ![](capturas/D_1_inicio.png) | ![](capturas/D_2_salida_arrastre.png) | ![](capturas/D_2b_atajos.png) | ![](capturas/D_3_studio.png) | ![](capturas/D_4_panel.png) | ![](capturas/D_5_perfil.png) | ![](capturas/D_6_herramienta.png) |

**Caminos en la D** (los prueba `destinos_test.dart`, como los de las otras tres):

| Destinos | Camino |
|---|---|
| Daily, Studio, Versus, Panel y Perfil | Un toque en su icono de la isla, deslizar el dedo por la isla y soltar, o deslizar la pantalla |
| Las ocho herramientas y el simulacro a tu medida | Studio → su tarjeta, o pulsación larga en Studio → su atajo, desde cualquier sección |
| GramSwipe y MedGuess | Studio → «Juego rápido». MedGuess también en los atajos del Daily |
| Progreso mensual y aviso de resúmenes | Portada de Studio (si hay datos o pendientes) |
| Versus: crear, unirse con código, escanear | Sección Versus, o pulsación larga en Versus |
| Panel (`PanelSection`) | Sección Panel |
| Carné, racha, récord y dailys | Perfil: cifras bajo el nombre; el carné en «Tu carné» |
| Anillo de nivel y nivel | Alrededor del icono de Perfil y del avatar; «Nivel N · rango» bajo el nombre; la tarjeta en «Tu progreso» |
| Avatar, datos, campos del carné | Tocar el avatar; Perfil → Cuenta; el engranaje del carné |
| Inbox, Notificaciones, Créditos de IA, Navegación | Perfil → sus grupos, o pulsación larga en Perfil |
| Resto de ajustes, Premium y cerrar sesión | Perfil → sus grupos |

En tablet apaisada (1280×800): ![A](capturas/A_7_tablet_studio.png) ![B](capturas/B_7_tablet_studio.png) ![C](capturas/C_7_tablet_studio.png)

> Las capturas salen de `test/variantes/capturas_test.dart` (390×844, con dobles sin red y la fecha
> fija en el 22/11/2026). Los datos que se ven (nivel 12, 9 días de racha, el Panel…) son de
> prueba; en la APK todo es de producción, con tu cuenta. El sobre del daily sale en su estado
> «¡Daily completado!», porque el juego de Flame no se pinta en un test.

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
    Tarjeta --> Cartera: atrás / tirar de la pestaña hacia abajo
    Tarjeta --> Herramienta: tocar una ficha (crece desde ella)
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
    Herramientas --> Herramienta: soltar / tocar
    Herramientas --> Seccion: «Abrir Studio»
    Seccion --> Anillo: tocar el orbe
    Seccion --> Herramienta: tocar una teja (transformación de contenedor)
    Seccion --> Daily: atrás
    Anillo --> Daily: atrás / tocar fuera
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
    Daily --> Perfil: tocar el avatar
    Hoy --> Capitulo: índice al pie de la portada
    Paleta --> Capitulo: elegir una sección
    Paleta --> Herramienta: elegir una herramienta, un ajuste o una acción
    Hoy --> Herramienta: tocar una propuesta del día
    Capitulo --> Herramienta: tocar una entrada
    Capitulo --> Hoy: atrás
    Hoy --> Daily: atrás / ×  / botón DAILY
    state Capitulo {
        Studio
        Versus
        Panel
        Perfil
    }
```

---

## Cambiar de variante

- Hay una pastilla **A·B·C**, discreta y arrastrable, arriba a la derecha (las cabeceras de las tres
  le dejan el hueco). Si la sueltas, se pega al borde más cercano y su sitio se guarda. Tócala
  para ver las tres letras y pulsa la que quieras.
- También puedes mantener pulsado el elemento principal (el canto, el orbe o la barra).
- O ir a **Perfil → Navegación** en cualquiera de las tres (sustituye a «Barra de navegación»).
- La última variante usada se guarda en `SharedPreferences` (`variantes.ultima`) y se lee antes del
  primer fotograma. La primera vez es la A.
- En las apps de una sola variante (`cartera`, `orbita`, `hoy`), el sabor llega a Dart como
  `appFlavor` y fija la variante: no hay pastilla y no se puede cambiar.
- Cambiar de variante no cierra la sesión ni reinicia nada. Solo se cambia el armazón que cuelga de
  `StartupGate`, y los providers de `MIRDailyApp` (sesión, daily, progreso, avisos…) son los mismos.
  La vieja se va antes de que entre la nueva, para que nunca haya dos sobres de Flame montados, y
  la nueva se monta en el daily. Lo prueba `contratos_test.dart`.

## Inventario: destino → camino en A, B y C

Es la checklist completa de lo que hoy se alcanza desde `MainNavigation`. Cada fila es una prueba
de `test/variantes/destinos_test.dart`, que recorre el camino con toques reales en las tres
variantes: 40 × 3 = 120 pruebas, todas en verde.

| # | Destino | A · Cartera | B · Órbita | C · Hoy |
|---|---|---|---|---|
| 1 | Sobre del daily (`QuizScreen`) | Al abrir; lomo «Daily» o su tarjeta en la cartera | Al abrir; satélite «Daily» o atrás | Al abrir; botón DAILY de la barra; atrás desde Hoy |
| 2 | Quiz del daily (`DailyQuizScreen`) | Abrir el sobre (sin cambios) | Igual | Igual |
| 3 | Resultados / historias (`ResultsScreen`) | Al acabar, o «Ver resultados» en «¡Daily completado!» | Igual | Igual; también «Ver resultados» en el titular de Hoy y en la paleta |
| 4 | «¡Daily completado!» → MedGuess | Botón del daily (sin cambios) | Igual | Igual |
| 5 | Simulacro a tu medida (`abrirSimulacroAMedida`) | Tarjeta Studio → destacado | Studio → tarjeta destacada | Hoy → propuesta; capítulo Studio → destacado; paleta |
| 6 | Progreso mensual | Tarjeta Studio (si hay datos) | Studio (si hay datos) | Capítulo Studio (si hay datos) |
| 7 | Aviso de resúmenes | Tarjeta Studio (si hay pendientes) | Studio (si hay) | Hoy (primera propuesta) y capítulo Studio |
| 8 | Mazos (`DecksScreen`) | Studio → ficha | Arco de herramientas; Studio → teja | Capítulo Studio → 01; paleta |
| 9 | Flashcards (`FlashcardsScreen`) | Studio → ficha | Arco; teja | Hoy (si hay para hoy); Studio → 02; paleta |
| 10 | Simulacros (`SimulacroScreen`) | Studio → ficha | Arco; teja | Studio → 03; paleta |
| 11 | Electros (`ElectrosHubScreen`) | Studio → ficha | Arco; teja | Studio → 04; paleta («ecg») |
| 12 | Mapas mentales (`MapasScreen`) | Studio → ficha | Arco; teja | Studio → 05; paleta |
| 13 | Resúmenes (`ResumenesScreen`) | Studio → ficha | Arco; teja | Studio → 06; paleta |
| 14 | Biblioteca y guías (`LibraryScreen`) | Studio → ficha | Arco; teja | Studio → 07; paleta («guías») |
| 15 | Minijuegos (`MinijuegosScreen`) | Studio → ficha | Arco («Juegos»); teja | Studio → 08; paleta |
| 16 | GramSwipe | Studio → «Juego rápido» | Studio → teja | Studio → enlace; paleta |
| 17 | MedGuess | Studio → «Juego rápido» | Studio → teja | Hoy («Reto del día»); Studio; paleta |
| 18 | Versus: crear sala / unirse con código / escanear QR | Tarjeta Versus (boleto) | Sección Versus | Capítulo Versus; paleta («Crear sala», «Unirse», «Escanear») |
| 19 | Enlace de sala entrante (QR / WhatsApp) | Saca la tarjeta Versus y entra solo | Va a Versus y entra solo | Abre el capítulo Versus y entra solo |
| 20 | Panel: progreso global, la más fallada, esfuerzo, mapa de calor y puntos débiles (`PanelSection`) | Tarjeta Panel | Sección Panel | Capítulo Panel; paleta |
| 21 | Escaparate Premium «Próximamente» | Perfil → «Hazte PRO» | Perfil → «Hazte PRO» | Perfil → recuadro Premium; paleta |
| 22 | Carné (`ProfileCard`), racha, récord y dailys | Tarjeta Perfil | Sección Perfil | Capítulo Perfil |
| 23 | Anillo de nivel y nivel (`AnilloNivel`, `ProgressSection`) | Lomo de Perfil y tarjeta Perfil | Alrededor del orbe y en Perfil | Avatar de la barra y capítulo Perfil |
| 24 | Editar avatar | Perfil → Cuenta; tocar la foto del carné | Igual | Igual; paleta |
| 25 | Editar tus datos (`showProfileEditor`) | Perfil → Cuenta; tocar la bio del carné | Igual | Igual; paleta |
| 26 | Campos del carné | El engranaje del carné | Igual | Igual |
| 27 | Rehacer el perfil (`OnboardingScreen`) | Perfil → Cuenta | Igual | Igual; paleta |
| 28 | Créditos de IA (`CreditosScreen`) | Perfil → Cuenta | Igual | Igual; paleta |
| 29 | Inbox (`AvisosScreen`) y su globo | Perfil → Cuenta; globo en el lomo de Perfil | Perfil; globo en el orbe | Perfil; globo en el avatar de la barra; paleta |
| 30 | Ayuda (FAQ) | Perfil → Cuenta | Igual | Igual; paleta |
| 31 | Notificaciones (recordatorio del daily) | Perfil → Preferencias | Igual | Igual; paleta |
| 32 | Privacidad y eliminar cuenta (`openPrivacySheet`) | Perfil → Preferencias | Igual | Igual; paleta |
| 33 | «Barra de navegación» → **Navegación (variante A·B·C)** | Perfil → Preferencias | Igual | Igual; paleta |
| 34 | Tutoriales (interruptor y volver a verlos) | Perfil → Preferencias | Igual | Igual; paleta |
| 35 | Novedades (sello del build) | Perfil → Preferencias | Igual | Igual; paleta |
| 36 | Apertura del sobre | Perfil → Jugabilidad | Igual | Igual; paleta |
| 37 | Música de fondo y volumen | Perfil → Sonido | Igual | Igual; paleta |
| 38 | Música de la pantalla de carga | Perfil → Sonido | Igual | Igual; paleta |
| 39 | Simular metas cumplidas (solo con el sello visible) | Perfil → Pruebas | Igual | Igual; paleta |
| 40 | Cerrar sesión | Perfil, al pie | Igual | Igual; paleta |

«Ayuda (FAQ)» no hace nada en la app de siempre (su `onTap` está vacío). En las variantes abre una
hoja que dice que llega pronto y remite a los tutoriales. Lo mismo ocurre con el botón de
compartir de la cabecera del Perfil, que tampoco hace nada y no se ha llevado.

## Contratos que se mantienen en las tres

Los prueba `test/variantes/contratos_test.dart` (51 pruebas).

- **`QuizScreen(onPackStateChanged:, isVisible:, justOnboarded:)`.** `isVisible` solo es verdadero
  con el daily a la vista: en la A, con su tarjeta fuera; en la B, con el daily delante y el anillo
  cerrado; en la C, sin páginas encima. Ningún gesto de navegación nace en la zona del sobre: los
  tres elementos principales van en el borde de abajo, por debajo de la leyenda de siglas (que
  deja 104 px). Arrastrar desde el sobre en las cuatro direcciones no cambia nada.
- **`justOnboarded`.** La entrada marcada y lenta del sobre y del elemento principal se hace solo
  con la primera variante que se ve.
- **`pestanaPedida`.** Cada variante traduce `studio`, `versus`, `quiz`, `premium` y `perfil` a su
  destino. `premium` lleva al Panel.
- **Tutoriales.** `anclaNavPestanas` está en el elemento principal de cada variante (una sola vez),
  y `anclaStudioSimulacro`, `anclaStudioMazos`, `anclaStudioFlashcards` y
  `anclaStudioSimulacros`, con `TutorialListo(tutorialStudio)`, en cada portada de Studio.
- **`PopScope`.** Con un tutorial o una celebración encima, el atrás no cierra la app; con un
  tutorial abierto, lo salta. Fuera de eso, el atrás sube un nivel dentro de la variante: en la A,
  tarjeta → cartera → daily; en la B, anillo o sección → daily; en la C, capítulo → Hoy → daily.
  Solo en el daily deja salir.
- **Avisos.** El contador se refresca al volver a la app y el globo se ve siempre en el elemento
  principal.
- **Primer arranque.** Se sigue haciendo la pregunta de los recordatorios del daily, una sola vez
  por arranque aunque cambies de variante.
- **Rendimiento.**
  - Lo que no se ve lleva `TickerMode` apagado y `Offstage`.
  - Las secciones se montan la primera vez que se ven y luego se conservan.
  - Ningún gesto reconstruye las pantallas: las animaciones mueven hijos ya construidos y la
    estructura de cada capa es fija, así que tampoco se desmonta nada.
  - El Panel no pide nada hasta que se ve.
  - El cristal de la B no usa `BackdropFilter` por tarjeta; solo hay uno, a pantalla completa, y
    solo mientras el anillo está abierto.
- **Tablet y horizontal.** La A pone el canto en vertical a la izquierda, como el raíl de siempre.
  La B mantiene el orbe y limita el radio del arco. La C centra la barra (560 px como máximo). Las
  tres están probadas sin desbordes a 360×640, 1280×800 y 800×1280.
- **Enlaces de sala de Versus.** Antes, la pestaña Versus vivía montada al lado del daily y consumía
  el enlace. Ahora lo escucha el armazón común, que lleva a Versus y entra en cualquier variante.
- **Red.** No hay clientes nuevos. Versus, resúmenes y flashcards usan los servicios de siempre
  (`ApiService`, `ResumenesApi`, `VersusApi`).

**Textos de los tutoriales que no casan del todo** (no se han tocado los guiones):

- `daily.v2`, cierre: «En la barra está todo lo demás. Según vayas entrando en cada pestaña…». En A
  señala el canto de la cartera y en B el orbe; en la C la barra existe y casa. En A y B no hay
  barra ni pestañas.
- `studio.v3`: «Esto es el Studio…» casa en las tres. En la C, «el Studio» es el capítulo 2.
- `daily.v2`, despedida: «…enciéndeme en tu Perfil, en Preferencias». En las tres el interruptor
  está en Perfil → Preferencias, así que casa.

## Librerías

| Paquete | Para qué | Por qué |
|---|---|---|
| `animations` 2.2.0 (equipo de Flutter) | B: `OpenContainer`, la transformación de contenedor de las tejas de Studio en su herramienta. C: `showModal` con `FadeScaleTransition` para la paleta | Es Dart puro, sin código nativo, y hace transiciones Material con sentido espacial. Además ya estaba en la caché de pub. Compila en release arm64 |

El resto sale del propio Flutter:

- `SpringSimulation` para el muelle de la cartera (A).
- Una ruta propia, `RutaEspacial`, que hace crecer la herramienta desde la ficha (A) o desde el
  satélite (B).
- `BackdropFilter` para el anillo (B).
- `HapticFeedback` en lomos, satélites, cambios de variante y botones.

No se ha añadido ninguna fuente: las tres usan Lexend, que ya venía empaquetada. La C consigue el
aire editorial con tamaños, pesos, versalitas, filetes y numeración, no con una fuente nueva. No se
descarga nada en tiempo de ejecución.

`SharedAxisTransition` (eje Z) se descartó para la B: envuelve al hijo en un widget distinto al
entrar y al salir, y eso desmontaba la sección. Con el sobre, eso habría reiniciado el daily. La
profundidad de la B se hace a mano, con estructura fija.

## Cambios en ficheros existentes

| Fichero | Cambio | Por qué |
|---|---|---|
| `lib/main.dart` | Parámetro opcional `armazon` (`ArmazonBuilder`) en `MIRDailyApp` y `StartupGate`, que llega a `_OnboardingGate`. Si es `null`, se monta `MainNavigation` como siempre | Es la única forma de montar otro armazón detrás del login, la carga y el onboarding sin duplicar `StartupGate`. Con el valor por defecto, la app de siempre no cambia |
| `lib/main.dart` (25/11/2026) | Parámetro opcional `pantallaCarga` (`PantallaCargaBuilder`) en `MIRDailyApp` y `StartupGate`. Si es `null`, se monta `LoadingScreen` como siempre | Para que la D tenga su propia pantalla de carga con la misma precarga (`AppWarmup`) y el mismo `onContinue`. Con el valor por defecto, la app de siempre no cambia |
| `pubspec.yaml` / `pubspec.lock` | Dependencia `animations` | Ver «Librerías» |
| `android/app/build.gradle.kts` | Cuatro sabores (`todas`, `cartera`, `orbita`, `hoy`), cada uno con su `applicationIdSuffix` y su `manifestPlaceholders["appLabel"]`, y `packaging.jniLibs.excludes` de `x86_64`, `x86` y `armeabi-v7a` | Para que las variantes convivan entre ellas y con «MIRDaily» y «MIRDaily nueva». La exclusión hace falta en un emulador x86_64: las librerías x86_64 sueltas de MLKit, CameraX y datastore le hacían elegir ese ABI, donde no hay `libflutter.so`, y la app no arrancaba. Solo se compila arm64, que el emulador traduce. Un `ndk.abiFilters` no bastaba, y de paso la APK baja de 54 a 45 MB |
| `android/app/src/main/AndroidManifest.xml` | `android:label="${appLabel}"` | Lo mismo |

No se ha tocado nada más de `lib/`. El daily (`lib/features/quiz`, `lib/features/daily` y
`lib/features/results`), el kit sticker (`lib/shared/sticker`) y el tema (`lib/core/theme`) están
intactos: `git diff --stat v7 -- …` sale vacío. B y C llevan su propio `Theme` envolviendo sus
superficies, y el daily conserva el de la app.

`lib/main_variantes.dart` repite el arranque de `main.dart` (servicios y plugins) para no tener que
cambiar más `main.dart`. Si en `v7` se añade un servicio al arranque, hay que añadirlo también ahí.

## Hallazgos de paso (no corregidos: son de la app de siempre)

- `ResultsScreen` llama a `ProgressProvider.refresh()` dentro de su `initState`, y el provider avisa
  en plena construcción. En modo depuración sale un aviso «setState() or markNeedsBuild() called
  during build» (en release no se nota). Es código del daily congelado, así que no se ha tocado; el
  test lo recoge y lo comprueba.
- La hoja de Notificaciones del Perfil de siempre pone sus `ListTile` sobre una caja con color, y
  Flutter avisa en depuración de que sus salpicaduras no se ven. La copia de las variantes usa un
  `Material`.
- Con dos o tres apps instaladas que registran el mismo esquema `com.mirdaily.app://auth-callback`,
  Android puede preguntar con qué app volver del login de Google, o volver a otra. El login por
  correo no depende del id. No se ha podido probar en el móvil (ver «Sin verificar»).

## Calidad

- `flutter analyze`: 0 errores y 295 avisos, los mismos que en `v7`. Ninguno es de `lib/variantes/`
  ni de `test/variantes/`.
- `flutter test`: 1043 en verde (798 de siempre más 245 nuevos).
  - `destinos_test.dart`: 161 pruebas, los 40 destinos × 4 variantes y las tarjetas de herramientas de la D.
  - `contratos_test.dart`: los contratos en las cuatro, las apps de una sola variante, y el arrastre y la
    recogida de la isla de la D.
  - `capturas_test.dart`: 9 pruebas, que generan las 33 capturas (con las dos de la carga de la D).
  - `carga_seda_test.dart`: la carga de la D (el «Continuar» llega con la precarga y abre al acabar
    la salida) y que cada variante monta su pantalla de carga.
- Los tests usan dobles sin red. `ApiSinRed` hereda de `ApiService` con un cliente HTTP simulado
  que contesta 503 a todo; el resto de clientes van por él. Además, el entorno de test de Flutter
  devuelve 400 a cualquier otra conexión. Nunca se escribe en producción.

## Sin verificar

- No se ha instalado en el móvil: el 22/11/2026 no estaba conectado por USB. La APK está compilada
  y lista.
- El login con el id `.variantes` (sobre todo el de Google) no se ha probado en un dispositivo.
- La fluidez a 120 Hz en el OnePlus no se ha medido. Está diseñado para ello (ver «Rendimiento»),
  pero falta medirlo con el monitor de rendimiento en el teléfono.

## Estructura

```
lib/main_variantes.dart              punto de entrada de la APK de variantes
lib/variantes/
  comun/                             armazón común, contratos, variante, pastilla, destinos,
                                     ajustes, acciones de Versus, escaparate Premium, RutaEspacial
  a_cartera/                         variante A: armazón (canto, cartera, muelle), kit y portadas
  b_orbita/                          variante B: armazón (orbe, anillo, profundidad), tema y portadas
  c_hoy/                             variante C: armazón (pila de páginas, barra), paleta, Hoy y capítulos
  d_seda/                            variante D: isla, armazón, RutaSeda (desenfoques), tema, artes,
                                     portadas y pantalla de carga
test/variantes/                      arnés sin red, caminos, destinos, contratos y capturas
docs/variantes-navegacion/capturas/  capturas generadas por los tests
```
