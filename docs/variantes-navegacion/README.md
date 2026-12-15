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
- **Las secciones están a los lados**, como siempre, y se pasan también deslizando la pantalla.
  Desde el 26/11/2026 forman una **tira continua**, como la app de siempre: se mueven juntas,
  pegadas al dedo. Antes, la que se iba retrocedía y se oscurecía, y la nueva pasaba por encima.
  - **Saltos:** tocando la isla, a la sección de al lado se va con la curva de la D; más lejos, la
    tira pasa por las de en medio con la curva estándar de Android (`fastOutSlowIn`), sin salto en
    el primer fotograma.
  - **Precarga:** con la app quieta (1,8 s tras abrir y nunca a mitad de un gesto), se construyen
    todas las secciones, Panel incluido, para que ninguna se monte por el camino. Su
    `scrollCacheExtent` lo pone `PageView`.
  - **Entradas:** lo que se construye sin verse empieza ya en su sitio (las entradas de las
    tarjetas de Studio y de los títulos), así que llega terminado.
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
  variantes y la app de siempre siguen con `LoadingScreen`. Desde el 30/11/2026 no lleva botón de
  silenciar: la pantalla queda limpia y la música de la carga se apaga en Perfil → «Música al
  abrir».
- **Música propia** (`musica_seda.dart`, 25/11/2026). Es exclusiva de la D, y los temas se leen
  de dos carpetas, no del código:
  - `assets/audio/seda/carga/`: el primer fichero por orden alfabético suena en la carga una sola
    vez. No se repite, ni siquiera al volver de otra app.
  - `assets/audio/seda/fondo/`: desde el 30/11/2026 es el disco «Seda» del tocadiscos (ver abajo),
    el que suena de fábrica. Suena un tema, viene un silencio de 45 s y sigue otro. Los temas se
    barajan en cada entrada en la app y otra vez al acabar el disco, sin repetir seguido el último.

  El `pubspec.yaml` declara las dos carpetas solo para los sabores `seda` y `todas`. En `todas`,
  cada decisión comprueba que la D esté en uso. Con las carpetas vacías, o fuera de la D, suena lo
  de siempre.
- **Tocadiscos** (`features/musica/`, 30/11/2026). El selector de música de fondo de la app oficial
  (`v6`, rama `v7`, sin commit allí), con el estilo Pegatina, solo en la D: Perfil → «Música» lo
  abre con la transición de la D (la fila sigue teniendo su interruptor y dice qué disco está
  puesto) y el volumen pasa dentro. La estantería es la de la oficial con el disco «Seda» delante
  (portada propia: aurora coral e hilos de seda). Analógico va sin el tema de prueba de la oficial,
  que aquí ya suena en el disco de Seda.
  - Exclusivo de la D: `MusicaSeda.catalogo` es la estantería que ve `BackgroundMusic`. Con la D,
    la de Seda; con A, B o C, solo la de siempre (`kSoloLaDeSiempre`), elija lo que elija la D. En
    `todas`, cambiar de variante con la pastilla cambia el disco al momento.
  - Lo elegido se guarda en `settings.music_album`; sin elegir (`null`), el de fábrica del
    catálogo.
  - En tablet (30/11/2026): panel, discos y pie en una columna de 560 px como máximo; los discos en
    una rejilla de tres por fila, o en una sola fila si la tablet es baja (que el tocadiscos no se
    quede en miniatura). Los nombres de los discos se encogen antes que cortarse.
- **Tablet en horizontal** (30/11/2026). Las páginas de la D se leen en una columna de 680 px;
  Studio (liso y pegatina) y el Panel en tablero se abren hasta 1080 px (`PaginaSeda.anchoMaximo`,
  `tabletApaisadaSeda`): Studio pone las herramientas de cuatro en cuatro y el tablero va en dos
  columnas (resumen y la más fallada a la izquierda; «En detalle» a la derecha). Perfil, Versus y el
  Panel de siempre siguen en 680. El sobre del daily NO cambia de tamaño: es fijo a propósito
  (`PackGameBase.packDesignSize`) y lo atan las zonas de gesto del armazón y del carrusel.
- **Transición sin saltos** (`ruta_seda.dart`, 25/11/2026). La herramienta está a pantalla
  completa y en su sitio desde el primer fotograma, y la tarjeta es una ventana que crece y la
  descubre. Nada de miniatura que se agranda ni de cara ampliada. El primer fotograma, el que
  monta la herramienta, no cuenta como tiempo de animación (`_RelojSinSalto`), así que la
  tarjeta ya no aparece a media apertura. La estructura es la misma en movimiento y en reposo:
  al acabar, nada se recoloca. Con `--dart-define=SEDA_MEDIR=true`, cada apertura y cierre deja
  en logcat sus tiempos de fotograma (`medir_seda.dart`).
  El 26/11 se corrigió un salto al empezar: la ruta escuchaba `animation`, un proxy que durante
  el primer fotograma (Flutter monta la ruta fuera de escena para medirla) vale «completa». La
  portada se iba de golpe al fondo ese fotograma y el háptico de «posarse» sonaba al empezar.
  Ahora escucha al controlador.
- **Bienvenida propia** (`bienvenida_seda.dart` + `piezas_bienvenida.dart`, 26/11/2026). Es el
  onboarding de la D: recoge y envía lo mismo que `OnboardingScreen`, por los mismos endpoints,
  y cambia cómo se cuenta:
  - empieza con la misma aurora y el mismo logo que la carga;
  - una pregunta por pantalla: nombre y usuario, avatar en carrusel, objetivo y «Tu momento»
    (curso, especialidad y universidad, con buscador en hoja);
  - un **carné vivo** arriba que se rellena con cada respuesta, siempre del mismo alto;
  - pasos que se cruzan deslizando y desenfocando, y celebración con estallido coral.

  Se engancha con el parámetro opcional `onboarding` de `MIRDailyApp` (`onboardingVariantes`
  elige la D o el de siempre). En la D, «Rehacer el perfil entero» la abre en modo edición.
- **Orden nuevo de las pantallas de Studio** (25/11/2026). Mazos, Flashcards, Simulacros,
  Electros, Mapas, Resúmenes, Biblioteca y Minijuegos siguen con el estilo pegatina, pero
  reorganizadas para no saltar. Va detrás del interruptor `OrdenNuevo`
  (`lib/core/diseno/orden_nuevo.dart`), que solo enciende la D (`main_variantes.dart`). Fuera de
  ella cada pantalla es la de siempre, y las capturas de A, B y C lo vigilan. Para llevarlo a la
  app oficial basta con envolver `MIRDailyApp` en `OrdenNuevo(activo: true)`. Las piezas comunes
  están en `lib/core/diseno/piezas_orden.dart`:
  - `CabeceraOrden`: título en una línea, una frase y acciones, de alto fijo y sin animación de
    entrada. El título deja de repetirse en la barra de arriba.
  - `EsperaOrden`: el sitio de la lista vacío mientras carga, con un indicador discreto a partir de
    450 ms. Sustituye a los esqueletos, que no se parecían al contenido.
  - `AparicionOrden`: lo que llega se funde de una vez, sin cascada ni deslizamiento.
  - `RecuerdoOrden`: lo último visto en la sesión, en memoria y por cuenta. Al volver a abrir una
    herramienta se ve al instante y se refresca por detrás.

  Además, lo que llega tarde va debajo de la lista (la previsión de Flashcards y la de
  Resúmenes) y se quitan los rellenos y repeticiones: la tarjeta «En construcción» de Mazos, la
  tira de fijados de Mapas cuando ya van primeros, y el hueco de las tarjetas de mazo sin
  descripción. Las capturas de antes y después se sacan con `test/variantes/orden_capturas_test.dart`.
- **Dos Studio para comparar: liso y con pegatina** (27/11/2026). El Studio liso se veía muy plano,
  así que hay una segunda portada con un toque pegatina (`d_seda/studio_pegatina_seda.dart`,
  `PortadaStudioPegatina`). La lisa (`PortadaStudioSeda`) sigue entera. Se cambia en **Perfil →
  Preferencias → «Studio con pegatina»** y la elección se guarda (`seda.studio.estilo`). Sin elegir,
  sale la de pegatina. El interruptor solo existe en la D (`estilo_studio_seda.dart`: `StudioSeda`
  elige la portada y el armazón de la D le da el `EstiloStudioSeda`).
  - **Las mismas piezas y animaciones**, en el mismo orden: el halo que respira en «Para ti», el
    punto que late del aviso, la cifra del mes que cuenta, las ocho ilustraciones en bucle, la
    entrada escalonada y la herramienta que crece desde su tarjeta.
  - **La pegatina, ligera.** Trazo de tinta de 1,5 (el kit lleva 2) y sombra dura de 3 (el kit lleva
    5). La sombra ocupa su sitio, así que todas las caras quedan alineadas por los dos lados.
  - **Pegatina = se pulsa; dato = plano.** Solo lleva trazo y sombra dura lo que se toca (27/11,
    segunda vuelta: la cifra del mes con pegatina parecía un botón). La cifra del mes va plana
    sobre el papel: «+142» grande en coral, «preguntas este mes», el año debajo y la tendencia en
    una píldora suave sin trazo. Dentro de «Para ti», lo único con pinta de botón es «Empezar»; el
    emblema de la esquina va sin sombra.
  - **La pulsación se ve antes de abrir.** Al apoyar el dedo, la tarjeta se hunde contra su sombra,
    encoge un 3 % y se oscurece un toque. Si el toque es rápido, se termina de hundir y aguanta
    110 ms en total. Después vuelve con el muelle de la D y, cuando casi ha llegado (unos 250 ms
    tras el toque), sale lo que abre: la herramienta crece desde la cara ya posada o sube la hoja
    del simulacro. Un doble toque abre una sola vez. Lo que abre se lanza **fuera del fotograma**,
    como un toque normal. Si una ruta arranca a mitad de fotograma, su reloj cuenta desde él y el
    fotograma caro de montar la herramienta se come el principio de la animación (el «salto al
    abrir» de `RutaSeda`). Lo vigila el test de contratos «abrir una herramienta aparta y desenfoca
    Studio».
  - **Cada herramienta asoma su papel** en una franja arriba, teñida de su color, que se funde con
    el blanco antes del texto: renglones para lo que son fichas, papel milimetrado para el ECG, los
    mapas y los juegos, y lomos para la biblioteca.
  - **Textos normalizados.** Una sola escala (destacado 22, título 15, detalle 12,5, etiqueta 10,5 y
    rótulos en versalitas con su línea). Cada texto va en una línea y nunca se corta con «…»: si no
    cabe (móviles de 360), se encoge un poco. Las tarjetas hermanas tienen la misma anatomía, así que
    sus títulos y detalles caen a la misma altura. Las ocho descripciones tienen un largo parecido
    («Repaso espaciado», «Anverso y reverso», «Exámenes a medida», «Lectura del ECG»…).
  - Lo prueba `test/variantes/studio_pegatina_test.dart`. Este test comprueba el interruptor (solo en
    la D, se guarda, cambia la portada), las anclas del tutorial y las diez tarjetas en los dos
    estilos, que la pulsación va antes de la apertura (que sale entre 100 y 300 ms tras el toque,
    desde la cara), que un doble toque abre una sola vez y que las tarjetas hermanas miden lo mismo.
    Los tests del orden nuevo cuentan sus tiempos desde que se abre la herramienta
    (`esperarHerramienta` en `caminos.dart`), no desde el toque.
    Las capturas de los dos estilos, a 390 y a 360 de ancho, se sacan con la variable
    `CAPTURAS_STUDIO`.

  Liso y con pegatina, arriba y abajo: ![](capturas/D_3b_studio_liso_vs_pegatina.png)
- **Dos Panel para comparar: el de siempre y el tablero** (27/11/2026). El tablero
  (`d_seda/panel_tablero_seda.dart` + `graficas_tablero.dart`, `PortadaPanelTablero`) es el Panel
  rehecho como un dashboard. Usa los mismos datos y los mismos endpoints que el Panel de la web. El de
  siempre (`PortadaPanelSeda`: tres cifras y `PanelSection`) sigue entero. Se cambia en **Perfil →
  Preferencias → «Panel en tablero»** y se guarda (`seda.panel.tablero`); sin elegir, sale el tablero.
  Solo en la D (`estilo_panel_seda.dart`: `PanelSeda` elige la portada).
  - **Orden.** Primero, un resumen que no depende de un periodo:
    - la puntuación media de los últimos dailys como cifra grande («842 de 1300»), con el último
      daily frente a la media y su curva;
    - tres cifras iguales: racha (con récord), dailys en total y tiempo por pregunta;
    - el nivel como medidor («Faltan 385 XP para el nivel 13»);
    - los últimos 30 días, una barrita por día.

    Después va la más fallada de la semana. Al final, **«En detalle»** con un solo selector de
    periodo (7 días · 30 días · Todo) encima de todo lo que filtra: el esfuerzo (preguntas, horas,
    barra partida en aciertos, fallos y blancos, y reparto por modo), el acierto por asignatura y los
    puntos débiles.
  - **Qué se toca.** Una asignatura abre sus temas en una hoja. La más fallada abre la pregunta para
    volver a intentarla: primero se elige y luego se ve la buena y la que marcaste entonces. En la
    curva, un toque (o mantener y deslizar) da la puntuación, la fecha y el tiempo de ese daily. Es
    mantener, no arrastrar, para no pelearse con el deslizamiento entre secciones.
  - **Reglas de visualización.**
    - Una sola escala por gráfica: la del Panel de siempre mezclaba puntuación y tiempo en dos ejes.
    - Marcas finas, rejilla de un pelo y sólida, y el texto nunca del color del dato.
    - Los colores están comprobados con el validador de la guía de visualización, no a ojo: acierto
      azul `#2A7FA8` y fallo coral anaranjado `#D9603B`. El verde y el rojo de siempre no pasan la
      prueba de daltonismo. La actividad va en una sola escala de coral (`#E6A090` → `#B9533E`).
    - Los estados llevan icono además de color.
  - **Sin saltos.** Cada tarjeta guarda su sitio mientras carga, con un indicador discreto a los
    450 ms. Al cambiar de periodo, lo anterior se queda a media luz hasta que llega lo nuevo y las
    barras van de su valor al nuevo. Lo que se construye sin verse (la precarga de la tira) llega con
    las cifras ya en su valor; si se ve, cuentan y crecen.
  - Es un tablero de datos: nada lleva pegatina, y lo que se toca lleva su flecha.
  - Lo prueba `test/variantes/panel_tablero_test.dart`. Comprueba el interruptor (solo en la D, se
    guarda, cambia la portada), que salen todas las métricas, que el periodo manda en el esfuerzo,
    las hojas de temas y de la más fallada, y que lo precargado llega terminado. Las capturas se
    sacan con `CAPTURAS_PANEL`.

  El de siempre (dos primeras) y el tablero: ![](capturas/D_4b_panel_siempre_vs_tablero.png)
- **Daily renovado** (27/11/2026). El sobre es el de siempre: su pantalla, su textura y los tres
  gestos de abrirlo. Lo que viene después está rehecho: las cartas, el quiz, los resultados y el
  daily ya hecho. Se cambia en **Perfil → Preferencias → «Daily renovado»** y se guarda
  (`seda.daily.renovado`); sin elegir, sale el renovado. Solo en la D.
  - **El enganche.** Es neutro y está apagado por defecto, como `OrdenNuevo`:
    - `lib/core/diseno/daily_alternativo.dart` (`DailyAlternativo`): con él activo encima,
      `QuizScreen` monta el sobre con `soloApertura`;
    - `PackGameBase.startPayoff` hace que el sobre se vaya como siempre, pero sin repartir las cartas
      de Flame, y avisa en el acto;
    - `QuizScreen` empuja la ruta de la variante con la boca del sobre en pantalla (`bocaDelSobre`) y
      pinta su «daily hecho».

    La D lo pone siempre alrededor del sobre (`DailyAlternativoSeda`), encendido o no, para que al
    cambiar el ajuste no se vuelva a montar el sobre. Sin él, todo es como siempre: lo prueban los
    tests del sobre y los de A, B y C.
  - **1 · Las cartas** (`daily/flujo_daily_seda.dart`). De la boca del sobre salen las cinco cartas
    boca abajo, con el dorso coral. Se abren en mano con un muelle y se dan la vuelta una a una
    enseñando su sigla y su icono; debajo, la leyenda («CD Cardiología…»). Un toque lo adelanta.
  - **Barajar** (27/11, segunda vuelta). Al pulsar «Barajar y empezar», las cartas:
    - se vuelven boca abajo;
    - se juntan en un mazo;
    - se barajan en dos pasadas: el mazo se abre en dos mitades y se cierra intercalado;
    - se cuadran y vuelan arriba, donde cada carta se estira hasta convertirse en uno de los cinco
      tramos del progreso, al píxel (`GeometriaTramos`). El camino se curva, el alto se encoge antes
      que el ancho y el coral del dorso se apaga hasta el color de la pista.

    Con ellas se baraja el orden de las preguntas (`DailyProvider.barajar`, `azarSeda`): solo antes
    de contestar ninguna y sin cambiar el envío, porque cada respuesta lleva su `questionId`. El
    servidor guarda la posición en que se contestó y el repaso sale en ese orden. Los resultados
    emparejan cada carta y cada repaso con su pregunta por id, nunca por posición.
  - **Sin pistas durante el quiz.** La pregunta no dice la asignatura, y el progreso de arriba
    tampoco. La asignatura se ve al repartir y en los resultados.
  - **El progreso: los tramos** (`daily/barra_tramos_seda.dart`, 27/11). Cinco tramos a lo ancho,
    arriba, elegidos entre seis propuestas. Debajo va «Pregunta 2 de 5», donde al cambiar solo rueda
    el número. Lo pinta un solo pintor y lo mueve un solo reloj, con un muelle por tramo: es
    interrumpible y no reconstruye la pantalla.
    - Mientras lees, el tramo de ahora se llena solo con el tiempo, cada vez más despacio y sin
      llegar al final (no es una cuenta atrás). Lo recorre un brillo y su punta late.
    - Al elegir, da un salto y se tiñe del coral de lo principal.
    - Al pasar, se completa con un muelle mientras un cometa de luz lo cruza. Cuando el relleno toca
      el final, se infla, destella en blanco y suelta chispas desde ahí.
    - 0,3 s después se enciende el siguiente, con un halo, un empujón y un tic. Hasta entonces espera
      vacío: primero se ve completarse uno y luego arrancar el otro.
    - Al entregar, una ola de luz cruza los cinco y, mientras se corrige, laten en ola.
    - Sin animaciones del sistema, cada tramo está directamente en su sitio. El paso del reloj se
      limita a 1/30 s, para que un tirón no la haga saltar.
  - **Vibración** por el vibrador nativo (`VibraSeda`, sobre `HapticsService`). En OnePlus, Oppo o
    Realme, el háptico de Flutter suele quedar callado por un ajuste del sistema. Hay vibración en:
    - las cartas: cada una al posarse en la mano y al darse la vuelta, cada pasada del barajado, el
      mazo al cuadrarse y cada carta al llegar a su marca;
    - el quiz: elegir, pasar de pregunta, entregar, y si el envío va bien o falla;
    - los resultados: cada carta del resultado y el confeti;
    - el sello del daily hecho.
  - **2 · El quiz** (`daily/quiz_daily_seda.dart`). Sigue las reglas del de siempre al pie de la
    letra:
    - sin corrección al momento y obligando a elegir;
    - el tiempo de cada pregunta se mide igual (de que aparece a que se pasa, entre 1 s y 1 h);
    - se puede guardar en un mazo y reportar;
    - la música calla;
    - se envía con `DailyProvider.submit` y, si falla, se puede reintentar.

    Cada pregunta es una carta: al pasar, se descarta hacia la izquierda y la siguiente entra desde el
    mazo. Mientras se corrige, las cartas se barajan. Si un envío falla, volver a pulsar «Terminar»
    solo reenvía. El de siempre volvía a apuntar la última respuesta y la mandaba dos veces.
  - **3 · Los resultados** (`daily/resultados_daily_seda.dart`). Son una página que se lee de arriba
    abajo, no historias que avanzan solas:
    - tu resultado: la puntuación, las cinco cartas dándose la vuelta con su acierto o fallo (con
      icono), el tiempo y el reparto entre conocimiento y rapidez sobre 1300;
    - frente a los demás: el percentil, un histograma de las puntuaciones de hoy con la tuya en coral
      y las medias;
    - tu constancia: XP de hoy, racha, desafíos y nivel;
    - el ranking, con tu fila marcada;
    - el repaso de las cinco preguntas, que se abren para ver la buena, la tuya y la explicación,
      con guardar y reportar.

    Tiene los mismos efectos que el de siempre: refresca el progreso, carga los resultados y, al
    salir por donde sea, da permiso para celebrar. El permiso va en una microtarea, porque avisar en
    pleno desmontaje choca con el árbol bloqueado, y solo si la app sigue viva. Con 3 aciertos o
    más, confeti.
  - **El daily hecho** (`daily/hecho_daily_seda.dart`): un sello que se dibuja, lo que sacaste si se
    sabe, la cuenta atrás hasta el sobre de mañana (`relojSeda`, que los tests fijan) y «Ver
    resultados» y «MedGuess de hoy». El atajo «Resultados de hoy» de la isla también abre los
    renovados.
  - Lo prueba `test/variantes/daily_seda_test.dart`:
    - el interruptor (solo en la D, se guarda y cambia sin volver a montar el sobre);
    - que apagado todo es como siempre;
    - el recorrido entero, desde el sobre a los resultados y de vuelta al daily hecho: se comprueban
      el orden barajado (con semilla), que durante el quiz no aparece ninguna asignatura ni sigla,
      cómo se llenan los tramos (a 60 fotogramas por segundo: al llegar, con el tiempo, al elegir y al
      pasar), las
      cinco respuestas enviadas (pregunta en el orden jugado, opción y tiempo), que sin elegir no se
      avanza, el repaso en el orden jugado y la salida;
    - la confirmación al salir y el toque que adelanta las cartas.

    Las capturas se sacan con `CAPTURAS_DAILY`. Para que los datos de los resultados se vean, el
    arnés los da si se pide (`resultadosDePrueba`).

  El daily renovado, de las cartas al daily hecho: ![](capturas/D_8_daily_renovado.png)

- **28/11, decimoquinta ronda: sobres semanales.** La pantalla del daily tiene ahora tres sobres en
  vertical (`d_seda/sobres/`): **Electros** arriba, **el daily** en medio (el de siempre, intacto) y
  **Pruebas complementarias** abajo. Los dos nuevos son semanales (de lunes a domingo, en la hora del
  móvil) y de 5 preguntas. Solo en la D: lo monta su armazón y ni el sobre ni A, B o C saben de esto.
  - **El carrusel** (`carrusel_sobres_seda.dart`) es una tira vertical continua, con el muelle de la
    tira de secciones. A la derecha, un riel: la píldora coral del sobre que se ve y, solo mientras el
    dedo arrastra, el nombre de cada uno (en reposo taparía el sobre). Tocar una marca lleva a su
    sobre. La primera vez, la página se asoma sola para enseñar que hay más (`seda.sobres.pista`).
    - Lo que no se ve no anima, y el juego del sobre del daily para cuando no se ve.
    - «Atrás» y el icono Daily de la isla vuelven al sobre del día; atajo nuevo «Pruebas de la
      semana» en la pulsación larga del Daily.
    - Su deslizamiento no recoge la isla (no es el de una lista).
    - Convivencia de gestos con el sobre del día: rasgar es horizontal (sin conflicto); con
      **apretar**, si el dedo se queda quieto 140 ms sobre el sobre es un apretón y los sobres ya no se
      mueven aunque se escurra, y si arranca a moverse enseguida es un deslizamiento; con **retorcer**,
      lo que nace en el sobre es siempre del sobre (se desliza por encima o por debajo, o con el riel).
  - **Pruebas complementarias (MAQUETA)** (`sobres/pruebas/`): un sobre de laboratorio cerrado con
    una etiqueta. Se abre **despegándola por la esquina**: la esquina se levanta de vez en cuando, se
    agarra (solo ella: `ArrastreInmediato` gana a las dos tiras) y la etiqueta se dobla siguiendo al
    dedo, enseñando su revés (la línea del doblez es la mediatriz entre la esquina y el dedo). Antes
    de la mitad vuelve a pegarse con un muelle; pasada, sale volando, la solapa se abre hacia ti y los
    informes salen del sobre, se abren en mano y vuelan a los tramos del progreso (los del daily).
    - El quiz: el caso, la prueba y la pregunta; como el daily, hay que elegir y se corrige al final.
      Las pruebas se pintan (`vista_prueba.dart`): informes de laboratorio con lo que se sale del
      rango en coral y su flecha, y la curva flujo-volumen de la espirometría sobre la teórica,
      trazándose. Hay sitio para imágenes (`ImagenPrueba`) para cuando haya fuente real.
    - Resultados: un anillo con cuántas bien, las cinco en pequeño y el repaso (la primera fallada,
      abierta) con la prueba otra vez, las opciones marcadas y «La clave».
    - Hecho: sello, «N de 5 bien», la cuenta atrás al lunes y «Ver resultados».
    - Las 10 preguntas de ejemplo (`muestra_pruebas.dart`) están escritas para la maqueta: gasometría,
      dos espirometrías, hemograma, líquido pleural, LCR, función renal, tiroides, coagulación y
      hierro. Cada semana salen 5, sorteadas con la semana como semilla y con las opciones barajadas.
    - Salir a mitad no gasta el sobre. Lo hecho se guarda en el móvil (`seda.sobres.pruebas`) y la
      corrección es local: **con la fuente real, ambas cosas deben ir al servidor**, como el resto.
      No cuenta para estadísticas, XP ni racha (lo dice al pie de los resultados).
  - **Electros (MAQUETA BLOQUEADA)** (`sobres/electros/`): un sobre de papel de electro (rejilla
    milimetrada en coral) cerrado con un sello con candado. No se abre: las preguntas MIR con ECG aún
    no están marcadas en la BD. Se toca igual: pasar el dedo por la tira de abajo traza un ritmo
    sinusal latido a latido (un tic y un latido del sello por QRS); al soltar, la tira se apaga, el
    sello se sacude y avisa «Aún no se abre». En reposo, un punto la recorre como en un monitor.
  - Cambios fuera de `sobres/`: el armazón de la D (monta el carrusel alrededor del sobre y lo
    conserva con keep-alive, porque el del sobre ahora es de la tira vertical) y `OpcionSeda` (antes
    `_Opcion`, solo renombrada para que el quiz de Pruebas use la misma). El arnés da la pista por
    vista, para que no mueva la pantalla en el resto de tests.
  - Lo prueba `test/variantes/sobres_seda_test.dart` (23): la semana ISO y la cuenta atrás; que solo
    está en la D; deslizar, el riel y «atrás»; los tres estilos del sobre del día; despegar a medias
    (vuelve), fuera de la esquina (desliza), el recorrido entero hasta «hecho» y lo guardado; salir a
    mitad; semana pasada frente a esta; Electros sin abrirse; y la pista de la primera vez. Capturas
    con `CAPTURAS_SOBRES`.

  Electros, y Pruebas de la etiqueta al «hecho»: ![](capturas/D_9_sobres_semanales.png)
- **Dos Perfil nuevos: Retrato y Capas** (07/12/2026). Minimalistas, con la gramática de Material 3
  (indicadores ondulados, botones tonales en píldora, interruptores con marca, eje compartido) en el
  papel y el coral de la marca. El Perfil que ya había sigue intacto como «De siempre». Se elige en
  **Perfil → Diseño → «Estilo del perfil»** o con la **pulsación larga en Perfil → «Estilo del
  perfil»**, que también funciona desde el de siempre. Se guarda en `seda.perfil.estilo`; sin elegir,
  sale el Retrato. Solo en la D: `d_seda/perfil/`, sin tocar `comun/` ni A, B y C.
  - **Retrato** (`perfil_retrato_seda.dart`). Una sola lista:
    - arriba, tu avatar dentro del aro ondulado de tu nivel (la parte hecha ondea despacio), con el
      número colgando, y a su lado el nombre, el usuario y el rango;
    - «Editar perfil» (tonal) y «Tu carné» (contorno);
    - racha, récord y dailys, que cuentan hasta su valor, y tus últimos 30 días en barras que suben;
    - el nivel con una barra ondulada y lo que falta para el siguiente;
    - cuatro accesos (Inbox con su globo, Créditos IA, Recordatorio y Ayuda) y la banda PRO;
    - los ajustes en tarjetas con el icono en su pastilla coral, sin repetir lo que ya tiene botón.
  - **Capas** (`perfil_capas_seda.dart`). Una cabecera de aurora coral (tres luces que derivan) con
    el avatar, el nombre y «Editar perfil»:
    - al bajar se pliega en una barra: el avatar se recoge antes y el nombre sube detrás, sin pisarlo;
    - al tirar hacia abajo se estira;
    - debajo, fija, la pastilla «Tú / Ajustes», con un pulgar coral que se mueve con muelle. Se pasa
      de una pestaña a otra con el eje compartido: lo que se va sale por un lado y lo nuevo entra por
      el otro.
    - **Tú**: el nivel en un aro ondulado, tres teselas de cifras, un mes de actividad en calendario
      (de lunes a domingo, con el número del día; las casillas brotan una tras otra), el carné y PRO.
    - **Ajustes**: todos, con buscador (sin tildes y por palabras clave; dice cuándo no hay nada).
  - Comunes (`piezas_perfil_seda.dart`): los ajustes reagrupados (Cuenta, Diseño, Preferencias,
    Sonido, Pruebas), las filas, con una onda de tinta coral que nace donde toca el dedo, el
    interruptor de Material 3 y la entrada escalonada. Lo construido sin verse llega terminado, como
    el resto de la D, y lo que ondea se para fuera de la vista. Lo que hace cada ajuste es lo de
    siempre (`comun/ajustes.dart`).
  - Tests en `perfil_seda_test.dart` (21, más 7 de capturas con `CAPTURAS_PERFIL`). `D_5_perfil`
    sigue siendo el de siempre (`capturas_test` lo fija).

  Retrato y Capas: ![](capturas/D_5c_perfil_retrato_vs_capas.png)
- **Tercer Perfil nuevo: Claro** (07/12/2026, `perfil_claro_seda.dart`). Al usuario el salmón le
  cansaba, así que este va casi sin coral: tarjetas y filas blancas sobre el papel de siempre. El color lo ponen los iconos, cada ajuste con el suyo en su
  círculo tonal (sin repetir dentro de un grupo); los interruptores van en el color de su fila y el
  nivel, en el de su rango. Arriba van el avatar con el aro plano del nivel, el nombre, el rango,
  «Editar perfil» (relleno de tinta) y «Tu carné» (contorno). Debajo, tres cifras con su icono de
  color, el nivel con la barra de Material 3 (hueco y punto de parada), un mes de actividad en
  verdes, PRO en ámbar y los ajustes en **listas segmentadas**: la primera y la última fila muy
  redondeadas y dos píxeles de aire entre filas. Al tocar, la onda de Material (el resto de la D
  usa solo el muelle). Desde esta ronda es el Perfil por defecto; los otros tres siguen en el
  selector.

  - **Sin corte al llegar.** Al principio el fondo era blanco y, junto al papel del Panel, cortaba
    en seco al deslizar; tampoco bastó con fundirlo según entraba. Ahora el fondo es el papel de
    siempre y lo blanco son las tarjetas y las filas.

  Claro y el selector con los cuatro: ![](capturas/D_5d_perfil_claro.png)
- **Quinto Perfil: Esencial** (07/12/2026, `perfil_esencial_seda.dart`). Pedido «simplificado, sin
  redundancia, sin datos duplicados, con lo esencial». Tiene la estética del Claro y es el Perfil por
  defecto desde entonces.
  - **Quién eres, una vez:** la foto (tocarla la cambia; un lápiz lo indica, y no hay fila «Cambiar
    avatar»), el nombre, el usuario y una pastilla «Nivel N · rango» que abre tu progreso.
  - **Sin cifras:** racha, récord, dailys, XP y los últimos 30 días ya están en el Panel. Tampoco
    hay aro de nivel en la foto; el de la isla basta.
  - **Una fila por acción:** «Editar perfil» es una fila y no además un botón; el carné, otra.
    «Rehacer el perfil» pasa a «Volver a ver la bienvenida», en Ayuda.
  - **Solo valores bajo el título:** a la derecha de la fila, la versión, el disco, el gesto del
    sobre o la variante. No hay descripciones, ni «Activado» bajo un interruptor.
  - **Tests de la D:** los del Panel y el Studio miran el valor del interruptor, no el texto; el
    destino 22 busca las cifras en el Panel.

  ![](capturas/D_5e_perfil_esencial.png)
  - **El carné, en 3D** (`carne_3d_seda.dart`). Primero se hizo en el Esencial y el 08/12 se llevó
    a los cinco Perfil. En Capas, donde iba montado en «Tú», ahora es una fila que lo abre. Es una tarjeta que flota sobre
    un velo oscuro, sin desenfoque. Arrastrarla la inclina con perspectiva y un brillo la recorre;
    al soltarla vuelve con un muelle. Se le da la vuelta con un deslizamiento rápido de lado o con
    «Dar la vuelta»: en el dorso están el logo, el código de barras de la cuenta, el usuario y
    desde cuándo. Los toques de la cara (avatar, bio, campos) siguen funcionando.
    - **Recursos:** no existe hasta que se toca «Carné». Flota con un vaivén que se para solo a
      los 8 s sin tocarla y vuelve al tocarla. Las dos caras se construyen una vez; en cada
      fotograma solo cambia la transformación.
  - **Aperturas sencillas** (`ruta_suave_seda.dart`). Inbox, Créditos, Música y PRO ya no se abren
    con la transición de Studio (crecer desde la fila, desenfoques y portada que retrocede). Usan el
    eje compartido de Material: lo nuevo entra un poco desde la derecha y aparece, y lo de debajo
    se aparta un poco. Las hojas siguen siendo hojas.
- **Tu foto en la isla** (07/12/2026). El botón de Perfil de la isla lleva la foto de la cuenta
  (`avatarId`) en vez del icono genérico. Mantiene el aro y el número del nivel alrededor y el globo
  de avisos; bajo la lente lleva un filo blanco. También sale en la píldora recogida. La imagen se
  construye una vez por avatar, porque la isla se repinta en cada fotograma del arrastre. Sin sesión,
  el icono de siempre.

- **Versus renovado** (08/12/2026, `d_seda/versus/`). Todo Versus rehecho en el lenguaje de la D: la
  pestaña, la sala de espera, la partida y el podio. La lógica es la de siempre: el mismo
  `VersusRoomController` (canal, latido, avance de fase, reconexión, revancha), el mismo servidor y
  las mismas reglas que `VersusRoomScreen` y `VersusRunner`. Se cambia en **Perfil → Diseño →
  «Versus renovado»** y se guarda (`seda.versus.renovado`); sin elegir, sale el renovado. Solo en la
  D: ni la app de siempre ni A, B y C saben de esto.
  - **El enganche.** `AccionesVersus` (`comun/`) gana un campo neutro, `rutaSala`: con `null`, la sala
    de siempre. El armazón de la D lo pone mientras el interruptor está encendido y lo devuelve a
    `null` al irse. Por ahí pasan crear, unirse, el QR y los enlaces que llegan de fuera, así que
    todos abren la sala renovada.
  - **Pestaña** (`portada_versus_seda.dart`): la arena (tu foto frente a un hueco que espera rival,
    un «VS» que late y un chispazo entre los dos) con «Crear sala»; unirse con seis casillas que
    entran solas al sexto carácter, «Pegar» (saca el código de un mensaje de WhatsApp o del enlace)
    y el escáner; y los tres modos, cada uno con su animación pequeña.
  - **Sala de espera** (`lobby_versus_seda.dart`): el código en una tarjeta que se da la vuelta con
    un muelle para enseñar el QR; copiar y compartir; los jugadores en una rejilla con sitios libres
    que respiran (al entrar alguien, salta con un muelle y un tic en la mano). El anfitrión elige
    modo en tarjetas, vidas tocando corazones, asignaturas con su recuento (y «Todas») y preguntas
    con un selector deslizante; el botón de empezar va siempre abajo y, si falta algo, dice qué. El
    invitado ve en vivo lo que va eligiendo el anfitrión.
  - **Partida** (`partida_versus_seda.dart`): cara a cara antes de la primera pregunta (los dos
    entran por los lados y el «VS» cae desenfocado); cuenta atrás en un anillo con la asignatura que
    viene; un tramo por pregunta y una barra de tiempo continua que se vuelve teja al final; las
    opciones con su letra, que se bloquean al tocar; en `picks`, las caras de quién eligió qué; al
    destaparse, la buena se ilumina en azul y la tuya, si fallaste, tiembla. Solo después llega la
    clasificación, con los puntos contando y las filas adelantándose, o en Guardia el golpe: el fondo
    se desenfoca y el corazón se parte, y de la ficha del HUD se despega uno que cae. La corrección
    dice cuánto tardaste, cuenta los puntos y muestra los votos para seguir y cuánto queda.
  - **Podio** (`podio_versus_seda.dart`): las tres columnas suben de la tercera a la primera, tus
    cifras, la partida dibujándose en una gráfica (tú en coral, con el cero punteado si se baja de
    él), confeti si ganas y la revancha con su plazo. Quien no votó y ve que la revancha ya está
    abierta puede entrar.
  - **Tests** en `versus_seda_test.dart` (22): el interruptor (y que A, B y C no lo tienen), «Pegar»,
    la sala de espera de anfitrión e invitado, el QR, salir, y cada fase con un controlador de
    mentira, sin red. Las capturas se sacan con `CAPTURAS_VERSUS`.
  - **Visto en los tests:** con avisos vacíos, la pila del cuerpo se quedaba en 0×0 (el `Scaffold` da
    restricciones holgadas) y la sala de espera no se veía. Va con `StackFit.expand`.

  ![](capturas/D_10_versus_renovado.png)

  - **Pasada de animación de la partida y el podio** (08/12/2026, `efectos_versus_seda.dart`). Sin
    cambiar ni una regla ni el aspecto en reposo:
    - **Escenario:** el fondo de la partida son tres luces que derivan y cambian de ánimo con un
      fundido: calma coral, presión que late en teja en los cinco últimos segundos, azul al acertar,
      teja al fallar, golpe en Guardia y fiesta en el podio.
    - **Transiciones según qué entra y qué sale:** de la sala a la partida, un círculo con filo de luz
      que se abre desde el botón de empezar mientras la sala se hunde desenfocada; la cuenta atrás se
      «atraviesa» y la pregunta nace de dentro, desenfocada; la pregunta se descarta girando cuando
      llega la siguiente; la clasificación sube desde abajo mientras la pregunta se hunde.
    - **Presentación:** al chocar, onda expansiva, destello, chispas, temblor y retroceso de los dos.
      **Cuenta atrás:** el anillo late y suelta una onda con cada segundo; al acabar, estallido.
    - **Durante la pregunta:** tramos de arriba del color de cómo te fue en cada ronda; el actual
      respira. Reloj que late en los cinco últimos segundos (y vibra en los tres últimos si no has
      respondido); barra con chispa en la punta y resplandor teja al final.
    - **Al responder:** el coral se extiende desde el punto exacto del dedo y el candado cae
      rebotando; las demás opciones se apartan. En `picks`, las caras caen sobre su opción.
    - **Al destapar:** la buena se ilumina, la cruza un brillo y su ✓ se dibuja; si es la tuya,
      estallido de chispas y tus puntos salen volando en arco hasta su tramo, que se tiñe al
      recibirlos. Si fallaste, tu opción tiembla y la pantalla con ella.
    - **Clasificación:** cifras que ruedan como un cuentakilómetros, filas que se elevan al adelantar,
      la corona que salta al nuevo líder y flechas con los puestos ganados o perdidos.
    - **Golpe de Guardia:** el corazón se parte y estalla en esquirlas con una onda; la pantalla
      tiembla según la gravedad (perder una vida, caer).
    - **Podio:** el título cae y se asienta (con brillo si ganas), dos focos se cruzan y se mecen sobre
      el primero, la corona cae rebotando con chispas doradas, el ganador late en oro y los puntos
      cuentan rodando.
    - **«Reducir movimiento» del sistema:** sin partículas, vuelos, sacudidas ni deriva; todo llega
      igual.
    - **Lecciones:** en `initState` no se puede leer `MediaQuery` (va en `didChangeDependencies`); un
      envoltorio de transición debe tener SIEMPRE la misma estructura (recorte con `Clip.none`,
      desenfoque con `enabled`) o remonta la partida al acabar; el odómetro se mide con la letra del
      tema, no con la de por defecto; una escena que se descubre con un recorte necesita fondo opaco.
    - Tests: 6 más en `versus_seda_test.dart` (28 en total).

  ![](capturas/D_11_versus_animaciones.png)

- **MedGuess para el móvil** (10/12/2026, `d_seda/medguess/`). Pedido: «está fatal diseñado, todo
  ocupa demasiado y cuesta trabajo entenderlo». En el móvil, la pantalla de siempre no cabía (la
  tarjeta del término, un tablero de 6×5 casillas de hasta 56 px y la lista de pistas pedían scroll
  con el teclado fijo debajo) y el tablero hacía pensar en un Wordle, donde la posición importa.
  Aquí no: cada letra del intento que esté en el término lo destapa allí donde aparezca. La partida
  es la misma (servidor, `MedGuessController` y reglas); cambia cómo se cuenta.
  - **De arriba abajo:** la especialidad y el término, grande, con huecos hundidos (y sus sinónimos,
    más pequeños, bajo «o también»); los seis intentos en dos filas de tres, que dicen a la vez qué
    se ha probado y cuántos quedan («Quedan 4», en coral desde 2); y la pista abierta. Antes del
    primer intento, en el sitio de la pista, «Cómo se juega» en una frase.
  - **La bandeja**, al alcance del pulgar: una línea que dice qué hacer o qué ha pasado («Escribe una
    palabra de 5 letras», «Pulsa Enviar para probarla», «¡3 letras nuevas en el término!», o el
    aviso de palabra no válida, con la fila temblando), la fila de cinco casillas donde se escribe y
    el teclado propio. Una tecla en coral está en el término; apagada, no está.
  - **Causa y efecto a la vista.** Al enviar, las casillas del intento se voltean una tras otra y,
    justo cuando se da la vuelta una letra que está, sus huecos del término se encienden con un
    muelle y un destello (`destapadasPorIntento`). Mientras se voltea, la partida se ve como estaba
    (intentos, teclado y lo que queda) y el término no se enseña entero aunque el servidor ya lo
    mande. Después, el intento cae a su hueco y, si se ha abierto una pista, la tarjeta late con
    «Nueva».
  - **Al terminar**, la bandeja se convierte en el resultado: sello (que se dibuja si acaba de
    pasar), «Resuelto en 3 de 6 intentos» o «Era ASMA», y la cuenta atrás hasta el de mañana
    (medianoche, como el sobre). Si se gana, el término se enciende en ola coral; lo que no se
    destapó (el término al perder, los sinónimos siempre) aparece en gris.
  - **Un solo código de color** en intentos, teclado y ayuda: coral lleno, la letra está y la
    destapas; coral suave, ya la tenías; apagada, no está. En el término, una letra destapada sube
    (blanca, con su raya coral) y una oculta queda hundida.
  - **«?»** abre la hoja «Cómo se juega»: tres pasos, un ejemplo hecho con las piezas del juego
    (SALUD → A S _ A) y la leyenda. Las pistas abiertas se repasan deslizando la tarjeta o tocando
    sus puntos.
  - **Tamaños:** en un móvil bajo (menos de 700 de alto) todo se aprieta un punto para que quepan la
    pista y el teclado sin scroll; en tablet, columna de 520.
  - **El enganche** (`core/diseno/medguess_alternativo.dart`): `MedGuessScreen` es ahora un
    selector. Con un `MedGuessAlternativo` encima, pinta la pantalla que traiga; sin él, la de
    siempre (que pasa a ser privada, `_MedGuessClasico`, sin más cambios). Solo lo pone la D, encima
    del `MaterialApp` (`main_variantes.dart` y el arnés), así que llega a todas las entradas: Studio,
    Minijuegos, el atajo de la isla, el daily hecho y los resultados.
  - Tests: `medguess_seda_test.dart` (19): el enganche, lo que destapa cada intento, una partida
    ganada y una perdida a 360×640, 360×780, 390×844 con zonas seguras y 1024×768 (sin desbordes),
    la hoja de ayuda y repasar pistas. `studio_pegatina_test.dart` comprueba que desde Studio de la D
    se abre el de Seda, y `medguess_test.dart` sigue pasando con la de siempre. Las capturas, con
    `CAPTURAS_MEDGUESS`.

  Antes (la de siempre, tras dos intentos) y la de Seda al empezar, tras un intento, ganada y la
  ayuda: ![](capturas/D_12_medguess_movil.png)
- **Cabecera compacta en las herramientas de Studio** (10/12/2026). Con el orden nuevo, Mazos,
  Flashcards, Simulacros, Electros, Mapas, Resúmenes, Biblioteca y Minijuegos tenían arriba una barra
  con solo la flecha y, debajo, el título en su propia fila: dos filas casi vacías antes del
  contenido. Con la cabecera compacta, la flecha, el título y las acciones de la cabecera van juntos
  en la barra y debajo solo queda la frase. Se ganan unos 60 px para la lista (en Electros, para
  los dos pasos), y como la barra es fija, el título y sus botones siguen a mano al bajar.
  - **Interruptor** en **Perfil → Diseño → «Cabecera compacta»** (en los cuatro Perfil de la D), que
    se guarda (`seda.studio.cabecera_compacta`). Sin elegir, sale la compacta. La de siempre sigue
    entera: apagado, cada pantalla es exactamente la de antes.
  - **El enganche** (`lib/core/diseno/cabecera_compacta.dart`, `CabeceraCompacta`): apagado por
    defecto y solo con efecto si también está el orden nuevo. Lo pone la D encima del `MaterialApp`
    (`main_variantes.dart` y el arnés), porque las herramientas se abren en el Navigator raíz y no
    ven lo que pone el armazón. Por eso `EstiloCabeceraSeda` (`d_seda/estilo_cabecera_seda.dart`)
    se crea y se lee del disco en `main_variantes.dart`, antes del primer fotograma, y no en el
    armazón como los otros estilos de la D.
  - **Las piezas** (`piezas_orden.dart`): `barraOrden` (la barra, del color del fondo, sin sombra ni
    tinte), `TituloBarraOrden` (el título de la cabecera a 24 en vez de 28, con la fuente del tema;
    si no cabe, se encoge), `accionesBarraOrden` (los botones a ras del margen del contenido) y
    `cabeceraEnBarra(context)`. `CabeceraOrden(enBarra: true)` deja solo la frase.
  - **Qué va en cada barra:** Mazos, ajustes y papelera; Flashcards, «N para hoy»; Resúmenes, Crear
    con IA y papelera; Simulacros, su flecha y el historial (solo en el creador: en el test y los
    resultados, la barra de siempre). En los dos paneles de la tablet (Mazos y Flashcards) no hay
    barra y no cambia nada.
  - Tests: `cabecera_compacta_test.dart` (20): en las ocho, el título en la barra a la derecha de la
    flecha, sin repetirse dentro, y la flecha cierra; con la de siempre guardada, el título debajo;
    el interruptor cambia y se guarda, y solo está en la D. Las capturas, con `CAPTURAS_CABECERA`
    (`cabecera_capturas_test.dart`).

  La de siempre y la compacta, de dos en dos: ![](capturas/D_13_cabecera_compacta.png)
- **«Guardar en mazo» como en la web** (10/12/2026). El selector de mazos del daily, el simulacro
  y sus resultados pasa a ser el de la web desde el 28/11 (`SaveToDeckButton.tsx`,
  `deckPickerStore.ts`, `savedQuestionsStore.ts` y `membershipBatch.ts` del frontend). El aspecto de
  cada fila no cambia; cambia el orden y lo que se pide:
  - **El último mazo en el que guardaste sale arriba.** Uno en el que nunca has guardado cuenta desde
    que se creó, así que uno recién creado sale el primero. Es la misma regla que el servidor
    (`utils/selectorMazos.js`), con `decks.last_saved_at`, que el backend apunta en cada guardado
    desde la web o desde la app: el orden es el mismo en los dos sitios. Con el selector abierto no
    se mueve nada (el siguiente toque no cae en otro mazo); se reordena al volver a abrirlo.
  - **La lista se pide una vez** y vale 10 minutos para todas las preguntas. Se usa
    `GET /api/studio/decks`, la de la galería, y no el `/decks/selector` ligero de la web, porque
    trae el color de cada mazo, que la app pinta en cada fila. De cada pregunta solo se pide en qué
    mazos está (`GET /decks/membership`), y vale 10 minutos: reabrir una pregunta ya vista no pide
    nada. Entrar o salir de Mazos o del detalle de un mazo (donde se crean, borran y renombran
    mazos y se quitan preguntas), un 404 o cambiar de cuenta obligan a pedirlo otra vez.
  - **En el simulacro, todas sus preguntas de una vez** (`POST /decks/membership/batch`, troceado
    por encima de 250): la primera apertura del marcador trae dónde está cada una, y el icono de las
    demás sale ya marcado sin abrirlas. Lo que guardas con el lote en vuelo no lo pisa la respuesta
    vieja. El daily (5 preguntas) sigue pidiendo solo la suya.
  - **Un mazo creado desde el selector** entra arriba sin volver a pedir la lista, con la pregunta
    ya dentro. **Uno borrado en otro sitio** dice «"X" ya no existe» y sale de la lista.
  - Si el servidor no tuviera los endpoints de pertenencia, el selector sale como siempre.
  - **El enganche** (`lib/core/diseno/selector_mazos_nuevo.dart`, `SelectorMazosNuevo`): apagado por
    defecto; lo pone la D encima del `MaterialApp` (`main_variantes.dart` y el arnés). Lo que tiene
    en memoria vive en `features/decks/widgets/almacen_selector_mazos.dart`; lo pinta
    `save_to_deck.dart`. Sin interruptor en Perfil: es el comportamiento de la web.
  - Tests: `selector_mazos_nuevo_test.dart` (17): el orden, lo que dura la lista, el lote (de una
    vez, troceado, sin pisar lo guardado en vuelo), el cambio de cuenta, y en el popup el orden fijo
    al guardar y nuevo al reabrir, reabrir sin peticiones, el marcador de las demás preguntas, el
    404, crear un mazo, el servidor sin endpoints nuevos y, apagado, lo de siempre.
    `variantes/selector_mazos_seda_test.dart` (4): solo lo enciende la D. Las capturas (también las
    del buscador), con `CAPTURAS_SELECTOR`.

  Antes (el orden de la galería) y en Seda (el último usado arriba; la pregunta ya estaba en
  «Infecciosas MIR»): ![](capturas/D_14_selector_mazos.png)
- **Buscador en «Guardar en mazo»** (10/12/2026). Con 8 mazos o más (`umbralBuscadorMazos`), el
  botón «Nuevo mazo» del selector nuevo pasa a ser un campo «Busca o crea un mazo…». Con menos, buscar
  sobra y se queda el botón.
  - Filtra según escribes, sin tildes ni mayúsculas («logia» encuentra «Cardiología»), en el mismo
    orden de último uso. Si ningún mazo se llama así, la última fila es «Crear "…"», que lo crea
    arriba con la pregunta dentro y vacía el campo. Con menos de 3 letras solo se busca (un nombre
    necesita tres), y si ya hay uno que se llama igual sin contar tildes ni mayúsculas, no se ofrece.
    Intro crea solo cuando no hay ninguna coincidencia: nunca guarda en un mazo sin tocarlo.
  - Sin teclado al abrir: lo normal es tocar uno de los de arriba. Lo escrito se queda al guardar,
    para guardar en varios seguidos, y arrastrar la lista cierra el teclado.
  - Buscando, la tarjeta guarda el alto que tenía con todos los mazos: si se encogiera con cada
    letra, se recolocaría en el centro y el campo saltaría bajo el dedo.
  - Lo escrito no pasa de 60 letras (`maxNombreMazo`), también en «Nuevo mazo» del selector nuevo.
    Es una comparación de texto, no un patrón, y no sale del teléfono hasta que se toca «Crear», que
    usa el mismo `POST /api/studio/decks` de siempre. El backend no pone tope al nombre: eso se
    cierra en el servidor aparte.
  - Tests: `selector_mazos_nuevo_test.dart` (9 más, 26 en total): cuándo sale, sin teclado, el filtro
    y su orden, que el campo no se mueve, crear, que no ofrece duplicados ni nombres cortos, Intro,
    el tope y, con el teclado abierto a 360×640, sin desbordes y con al menos 3 mazos a la vista.

  Recién abierto, buscando «logia» y con uno que no existe: ![](capturas/D_15_buscador_mazos.png)
- **Guardar en otro mazo mientras estudias un mazo** (10/12/2026). El estudio de un mazo
  (`deck_study_screen.dart`) solo tenía «Reportar»; ni la app ni la web dejaban guardar la pregunta en
  otro mazo desde ahí (el botón estaba en el daily, el simulacro y sus resultados). En la D, junto a
  «Reportar» va el mismo marcador con el selector nuevo, sin el mazo que se estudia
  (`SaveToDeckButton(excluirMazo:)`): ya está ahí, y quitarla desde aquí descuadraría la sesión. Ese
  mazo tampoco cuenta para el marcador, que se pone verde si la pregunta está en otro. Sirve también
  al estudiar «Mis fallos»: lo que fallas se guarda en tus mazos sin salir. Fuera de la D el estudio
  no cambia. Tests en `selector_mazos_nuevo_test.dart` (3 más).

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
| Carné, racha, récord y dailys | Las cifras, en el Panel; el carné, en Perfil → «Carné» |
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
| 37 | Música de fondo y volumen | Perfil → Sonido | Igual | El tocadiscos (con el volumen dentro); la fila conserva el interruptor |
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
| `lib/main.dart`, `lib/core/audio/background_music.dart`, `lib/features/splash/intro_music.dart` (25/11/2026) | Parámetros opcionales `temaDeCarga` y `pistaDeFondo` en `MIRDailyApp`, que llegan a `IntroMusic(tema:)` y `BackgroundMusic(pistaDeFondo:)`. Con `null`, suenan `intro.mp3` en bucle y `main.mp3`, como siempre. (`pistaDeFondo` se sustituyó el 30/11/2026 por el catálogo del tocadiscos, ver más abajo) | Para que la D suene con sus propios temas (`d_seda/musica_seda.dart`) sin duplicar los reproductores. Con el valor por defecto, la app de siempre no cambia |
| `lib/main.dart`, `lib/core/audio/background_music.dart`, `lib/core/providers/settings_provider.dart`, `lib/core/config/app_config.dart`, `lib/features/musica/` (30/11/2026) | Se trae el tocadiscos de la oficial (`v6`, sin commit allí): `BackgroundMusic` con álbumes, `AlmacenMusica`, `settings.music_album` y `musicaBaseUrl`. Cambios sobre lo de la oficial: el catálogo se inyecta (`MIRDailyApp(catalogoMusica:)` → `BackgroundMusic(catalogo:)`, un `ValueListenable<CatalogoMusica>`), el álbum guardado puede ser `null` (el de fábrica del catálogo), los álbumes se pueden barajar (`AlbumMusica.barajar`) y hay portada `ArtePortada.seda`. `pistaDeFondo` desaparece | Para que el tocadiscos sea solo de la D y su disco suene de fábrica. Sin catálogo, el de siempre; la app de siempre de esta rama no tiene fila que lo abra |
| `pubspec.yaml` (25/11/2026) | `assets/audio/seda/carga/` y `assets/audio/seda/fondo/`, con `flavors: [seda, todas]` | La música de la D solo entra en esas APK |
| `pubspec.yaml` / `pubspec.lock` | Dependencia `animations` | Ver «Librerías» |
| `android/app/build.gradle.kts` | Cuatro sabores (`todas`, `cartera`, `orbita`, `hoy`), cada uno con su `applicationIdSuffix` y su `manifestPlaceholders["appLabel"]`, y `packaging.jniLibs.excludes` de `x86_64`, `x86` y `armeabi-v7a` | Para que las variantes convivan entre ellas y con «MIRDaily» y «MIRDaily nueva». La exclusión hace falta en un emulador x86_64: las librerías x86_64 sueltas de MLKit, CameraX y datastore le hacían elegir ese ABI, donde no hay `libflutter.so`, y la app no arrancaba. Solo se compila arm64, que el emulador traduce. Un `ndk.abiFilters` no bastaba, y de paso la APK baja de 54 a 45 MB |
| `android/app/src/main/AndroidManifest.xml` | `android:label="${appLabel}"` | Lo mismo |
| `lib/variantes/comun/acciones_versus.dart` (08/12/2026) | Campo `rutaSala` (null por defecto): si lo hay, `_abrirSala` abre esa ruta en vez de `VersusRoomScreen` | Para que la D abra su sala renovada desde crear, unirse, el QR y los enlaces. Sin él, A, B, C y la D apagada abren la de siempre |
| `lib/features/{decks,flashcards,simulacro,electros,mapas,resumenes,library,minijuegos}/…_screen.dart`, `lib/core/diseno/piezas_orden.dart` (10/12/2026) | Con `cabeceraEnBarra(context)`, la `AppBar` es `barraOrden(…)` (título y acciones de la cabecera) y `CabeceraOrden` lleva `enBarra: true` (solo la frase). Lo demás de cada pantalla, sin cambios; la rama de siempre queda tal cual | La cabecera compacta de la D. Sin `CabeceraCompacta` encima (A, B, C, la app oficial y la D con el interruptor apagado), lo de siempre |
| `lib/features/medguess/medguess_screen.dart` (10/12/2026) | `MedGuessScreen` pasa a ser un selector: con un `MedGuessAlternativo` encima (`lib/core/diseno/medguess_alternativo.dart`, nuevo) pinta la pantalla que traiga; sin él, la de siempre, que pasa a llamarse `_MedGuessClasico` sin más cambios | Para que la D tenga su MedGuess para el móvil en todas las entradas sin tocarlas. Sin el enganche (A, B, C y la app oficial), lo de siempre |
| `lib/features/library/sin_clasificar_screen.dart`, `lib/features/decks/{decks,deck_detail}_screen.dart` (10/12/2026) | Los avisos con botón («Movido a… · Ver la carpeta», «Deshacer») llevan `persist: false`; «Ver la carpeta» navega con el `Navigator` cogido al mostrar el aviso | Con el Flutter actual un `SnackBar` con acción no se cierra solo (`persist` vale `action != null`), y como lo pinta el `ScaffoldMessenger` de la app salía en todas las pantallas; fuera de «Sin clasificar» el botón usaba un `context` ya desmontado y no hacía nada. Es un arreglo de fallo: vale para todas las variantes y la app de siempre. Lo prueba `test/biblioteca_test.dart` |
| `lib/features/decks/widgets/save_to_deck.dart`, `lib/core/services/api_service.dart`, `lib/core/models/models.dart`, `lib/features/simulacro/simulacro_screen.dart`, `lib/features/decks/{decks,deck_detail,deck_study}_screen.dart` (10/12/2026) | El popup lee `SelectorMazosNuevo` y, encendido, usa `almacen_selector_mazos.dart`; `SaveToDeckButton` y `showSaveToDeckSheet` aceptan `lote`, que el simulacro rellena con sus preguntas; `ApiService` gana `getDeckMembership`, `getDeckMembershipBatch` y `crearMazo`; `Deck` lee `last_saved_at`; Mazos y el detalle de un mazo caducan el almacén al entrar y al salir; el estudio de un mazo lleva `SaveToDeckButton(excluirMazo:)` solo con `SelectorMazosNuevo` | El selector de «guardar en un mazo» de la web, solo en la D. Apagado (la app oficial, A, B y C), el popup hace lo de siempre y `lote` no se usa; caducar el almacén no cambia nada si nadie lo lee |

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
