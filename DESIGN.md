# DESIGN.md — Sistema Visual de Deadwax (V1)

> **Dirección base elegida:** **C · *Archival Museum* (Minimalismo de Galería / Objeto de Colección)** — íntegramente en modo **Obsidiana Oscura** para mantener unidad visual con todos los *skins* artesanales nocturnos.
> **Principio rector:** La interfaz base (*Deadwax Core*) desaparece con espacio negativo extremo, bordes limpios (`0px`–`2px`) y contraste quirúrgico para que las carátulas respiren como obras expuestas. Al abrir un disco con *skin* artesanal, el **Theme Engine** toma el control visual manteniendo intacta la ergonomía de reproducción.

---

## 1. Reglas Anti-*AI-Slop* y Disciplina Visual

1. **Cero clones genéricos de Spotify o SaaS:** prohibido `slate-950`, fondos azulados fríos genéricos, degradados neón, sombras difusas exageradas o *glow* gratuito en controles.
2. **Cero *cards* anidadas:** en *Archival Museum* las portadas se apoyan directamente sobre el lienzo sin cajas dentro de cajas; la separación ocurre por **espacio negativo**, rejilla estricta y *hairlines* de `1px`.
3. **Cero emojis en controles UI:** usar exclusivamente iconografía lineal coherente (trazo fino uniforme `1.5px`) o etiquetas tipográficas en mono (`DW-001`, `DISC 1/2`, `GAPLESS`).
4. **Cero diálogos nativos bruscos:** avisos de archivos faltantes, escaneo o errores IPC siempre inline o mediante *snackbars* sobrios sin interrumpir el audio.
5. **Integridad tipográfica en títulos largos:** pistas largas reales como `Hero (feat. Mick Jones, Paul Simonon & Diplo)` o `Analog 2 (feat. Tyler, the Creator & Syd)` deben truncarse limpiamente con elipsis en listas y envolver con elegancia en *Now Playing*, sin desbordar jamás en `360px` (Android) ni romper la rejilla en Desktop.
6. **Cifras siempre tabulares:** cualquier contador de tiempo, número de pista, bitrate, frecuencia o tamaño de cola usa fuente monoespaciada con `FontFeature.tabularFigures()`.

---

## 2. Identidad Base — *Deadwax Core* (*Archival Museum*)

### 2.1 Tokens de Color

| Token | Obsidiana (Dark) | Uso previsto |
| :--- | :--- | :--- |
| `bgCanvas` | `#080808` | Lienzo principal de estantería y vistas base |
| `bgSurface` | `#0E0E0E` | Sidebar desktop, barra inferior de reproducción, hojas modales |
| `bgElevated` | `#171717` | Estado activo/hover de filas, pestañas activas |
| `borderHairline` | `#202020` | Líneas divisorias estructurales `1px` |
| `inkPrimary` | `#F8F8F8` | Títulos, pista activa, iconos primarios |
| `inkSecondary` | `#8A8A8A` | Artistas, metadatos secundarios, botones inactivos |
| `inkMuted` | `#525252` | Números de catálogo, placeholders, ticks |
| `accentPrimary` | `#F8F8F8` *(inverso `#080808`)* | Botón Play, barra de progreso activa, indicador de selección |
| `stateLive` | `#33C26A` | LED discreto de estado (Discord RPC conectado / Gapless activo) |
| `stateWarn` | `#D49449` | Archivo no disponible o tag incompleto |
| `stateError` | `#D64531` | Errores de escaneo o lectura de audio |

### 2.2 Sistema Tipográfico Base (*Deadwax Core*)
- **Display / Titulares de sección y álbum (`fontDisplay`):** `Syne` (`600`–`700`, tracking ligeramente ajustado `-0.02em`). Alternativa directa si falta un glifo: `Space Grotesk`.
- **UI y Lectura (`fontUi`):** `DM Sans` (`400`–`600`, nunca `Inter`).
- **Instrumentación y Catálogo (`fontMono`):** `JetBrains Mono` con `tabularFigures` obligatorio para `DW-001`, tiempos `01:54 / 05:02`, `MP3 · 320 KBPS`, `DISC 1/2`.

### 2.3 Geometría y Ritmo Espacial
- **Radios:** `0px` en portadas y divisores estructurales de la estantería (*estética de obra enmarcada en galería*), `2px`–`4px` máximo en botones interactivos pequeños y pills de estado, `999px` reservado únicamente al botón circular de Play/Pause.
- **Portadas en estantería:** relación `1:1` limpia sin caja alrededor; debajo únicamente 3 líneas sobrias:
  1. Fila micro en mono: `DW-001` a la izquierda + etiqueta `SKIN` (si tiene skin artesanal) o `CORE` a la derecha.
  2. Título del álbum (`inkPrimary`, 1 línea con elipsis).
  3. Artista + línea técnica fina opcional (`14 TRACKS · RTF` o `2 DISCS · 33 TRACKS`).

---

## 3. Contrato del *Theme Engine* (`AlbumSkin`)

Para evitar duplicar lógica de reproducción entre discos, todo skin en `lib/ui/themes/` implementa el mismo contrato `AlbumSkinSpec`:

1. **Capa de Tokens (`AlbumThemeTokens`):**
   - `canvas`, `surface`, `border`, `inkPrimary`, `inkSecondary`, `accent`, `progressFill`, `fontDisplay`, `fontUi`, `fontMono`, `backgroundPainter` (textura/grano/scanline opcional de bajo coste GPU).
2. **Capa de Artefacto Protagonista (`buildNowPlayingArtifact`):**
   - Widget artesanal propio del álbum (ej. contador de cassette en *nostalgia, ULTRA*, sello y etiqueta de cinta master en *Unreleased, MISC.*, barra continua *gapless* en *Endless*).
3. **Capa Compartida Inmutable (reutilizada por todos los skins):**
   - Controles accesibles (*Play/Pause, Anterior, Siguiente, Shuffle, Repeat, Seek, Volumen*).
   - Pestañas/hojas unificadas: **`TRACKLIST`**, **`LYRICS (.LRC)`**, **`LINER NOTES`** y **`UP NEXT`**.
   - En álbumes multi-disco, selector superior **`DISC 1` / `DISC 2`** (o separadores claros en lista).

---

## 4. Especificación de los 3 Skins Artesanales + Fallback

> **Nota de refinación tipográfica (S-04 / S-05):** Las tipografías listadas abajo para cada skin artesanal son una base inicial. Antes de implementar cada skin (`nostalgia, ULTRA`, `Unreleased, MISC.`, `Endless`), se consensuará con el usuario el uso de la **tipografía literal o lo más fiel posible al diseño físico/portada de cada disco** (empaquetada localmente para fidelidad 100 % offline).

### 4.1 Skin `nostalgia, ULTRA` (2011 · Mixtape · 35mm / Cassette)
- **Atmósfera:** Analógico cálido nocturno inspirado en fotografía Kodak 35mm, bosque oscuro y el naranja BMW E30 M3.
- **Paleta:**
  - Lienzo base: `#111813` con veladura radial muy sutil de `#E85A1E` (20 %) y verde pino `#1E4A30` (30 %).
  - Superficie: `#0D1510` (72 % opacidad) · Borde hairline: `rgba(244, 236, 216, 0.14)`.
  - Tintas: crema papel `#F4ECD8` (primaria) y `#A7AA9B` (secundaria).
  - Acento y barra de progreso: naranja E30 `#EF6A2D` → ámbar cálido `#F5A24C`.
- **Tipografía:** Display en `Instrument Serif` (*italic* para el título `nostalgia, ULTRA`), UI en `Plus Jakarta Sans`, instrumentación en `JetBrains Mono`.
- **Artefacto protagonista:** Ventana mecánica de cassette (*Chrome Type II*) con dos carretes de rotación lenta al reproducir (respetando reducción de movimiento y pausa), contador analógico (`COUNTER: A-03`) y acceso directo destacado al libreto real (`the thank yous` extraído del `.rtf`).

### 4.2 Skin `Unreleased, MISC.` (2013 · Archivo Bootleg · Doble Disco)
- **Atmósfera:** Estructura atmosférica gemela a `nostalgia, ULTRA` (veladuras radiales cálidas + grano analógico sutil, sin líneas de libreta) usando la paleta de la portada de la moto: grafito carbón, naranja bermellón y tonos arena manila.
- **Paleta:**
  - Lienzo base: carbón de archivo `#141413` con veladura radial sutil naranja bermellón `#D64531` (18 %) y neblina arena/grafito `#8E8A7E` (22 %).
  - Superficie: `#1C1A17` · Borde: `#2E2A24`.
  - Tintas: papel manila cálido `#EDE4D1` (primaria) y `#9C927F` (secundaria).
  - Acento: naranja/rojo bermellón `#D64531`.
  - Selector activo de disco: etiqueta invertida manila `#E3D6B9` con tinta `#161411`.
- **Tipografía:** `Caprasimo` (`unreleased,`) + `DM Sans` Light (`MISC.`) fiel a la carátula, `DM Sans` en pistas/UI y `JetBrains Mono` / `IBM Plex Mono` en instrumentación y sellos.
- **Artefacto protagonista (Escritorio):** Tarjeta de cinta *master* con sello inclinado `UNOFFICIAL ARCHIVE`, indicador de bobina (`REEL 1/2` / `REEL 2/2`), metadato de fuente de portada (`EMBEDDED APIC`) y conmutador prominente **`DISC 1 (15)` / `DISC 2 (18)`**.

### 4.3 Skin `Endless` (2016 · Álbum Visual · Monocromo Brutalista)
- **Atmósfera:** Escultórico, frío, arquitectónico y continuo; evocación sobria de transmisión VHS en blanco y negro.
- **Paleta:**
  - Lienzo base: obsidiana fría `#07080A` con *scanlines* horizontales casi imperceptibles (`rgba(255,255,255,0.025)`).
  - Superficie: `#0F1116` · Borde: `#1F222A`.
  - Tintas: platino `#E8EAEF` (primaria) y acero `#79818F` (secundaria).
  - Acento: blanco hielo `#FFFFFF` (puro contraste monocromo).
- **Tipografía:** Display geométrica fiel a la estética física (`Jost` SIL OFL en mayúsculas con tracking amplio), UI en `DM Sans`, datos e instrumentación en `JetBrains Mono`.
- **Artefacto protagonista:** Indicador continuo **`● GAPLESS STREAM`** con segmentos clicables de capítulo (`CH XX / YY`) y tiempo total del stream en escritorio (más una banda micro ultra-delgada adaptable en Android cuando el alto de pantalla lo permite sin desplazar los controles).

### 4.4 Skin `Deadwax Core` (Fallback para cualquier otro álbum)
- Hereda íntegramente los tokens de **Archival Museum** (*Obsidiana*).
- Aplica únicamente un velo ambiental extremadamente sutil (`<= 12 %` de opacidad en esquina superior) con el color dominante desaturado extraído de la carátula del álbum, garantizando contraste WCAG AA en todo momento.
- Permite asignar manualmente cualquiera de los skins artesanales desde los ajustes del álbum.

---

## 5. Ergonomía Dual: Windows Desktop vs. Android Mobile

### Windows Desktop (`>= 960px`, objetivo habitual `1280×720+`)
- **Colección (*Shelf* / personalizable):** barra de título limpia con indicador discreto `TRAY READY` *(en S-06 se integrará como barra de título custom sin bordes en Windows con arrastre de ventana, doble clic para maximizar y controles propios Minimizar / Maximizar / Cerrar + logo oficial de Deadwax para Windows y Android)*, sidebar lateral estrecha (`~205px`: *Colección/Shelf, Tracks, Up Next, Now Playing, Folders, Settings* — y *Skins* a partir de S-04 — + bloque inferior de estado `DISCORD RPC` y motor `LIBMPV`), rejilla amplia de 4 columnas (adaptativa a 3/5 según ancho) y barra inferior fija (`76px`) con controles, bloque izquierdo interactivo desplegable (`▲/▼`) para abrir/plegar *Now Playing*, accesos rápidos a `LRC`, `NOTES`, `QUEUE` y volumen.
- **Ergonomía de ratón y controles en escritorio:**
  - Cursor `click` (mano) uniforme en todos los elementos interactivos; **cero *tooltips* flotantes redundantes** en controles obvios (shuffle, anterior, play/pausa, siguiente, bucle, volumen/mute y cambio rápido claro/oscuro).
  - Desplazamiento fluido con interpolación suave de la rueda del ratón (`SmoothDesktopScrollController`) + barra de desplazamiento interactiva 1:1 y cero reconstrucciones del árbol principal durante los ticks de reproducción.
  - En álbumes de la colección: **1 clic** abre el detalle del disco y el botón circular de Play lo reproduce directamente (sin doble clic).
  - En filas de canciones (detalle de álbum, pistas y cola): **1 clic** selecciona la fila, **doble clic** reproduce la pista y **clic derecho** abre el menú contextual (*Reproducir, Añadir a la cola, Ir al álbum*) bajo el cursor (además del botón `...`).
  - **Cola estilo Spotify:** dividida en 3 bloques limpios (`SONANDO AHORA` → `SIGUIENTE EN LA COLA` con botón `VACIAR` que solo borra las canciones añadidas manualmente por delante del disco → `SIGUIENTE DESDE: <Álbum>` con solo las pistas restantes del disco).
- **Vista *Now Playing* (Skin activo):** composición asimétrica de 2 columnas (`~380px` izquierda fija con portada HD + artefacto táctil del álbum; columna derecha flexible con cabecera, pestañas `Tracklist / Lyrics / Liner Notes / Up Next`, lista scrollable y barra inferior de transporte).
- **System Tray:** pulsar `X` minimiza a bandeja por defecto (configurable en *Ajustes*) manteniendo la reproducción viva con consumo mínimo; menú contextual nativo (*Play/Pause, Previous, Next, Open Deadwax, Quit*).

### Android Mobile (`360px`–`430px`)
- **Colección (*Shelf* / personalizable):** rejilla limpia de 2 columnas con generoso espacio respirable, navegación a una mano (1 toque en pista reproduce inmediatamente), gesto **deslizar izquierda → derecha** sobre cualquier canción para añadirla a la cola sin sacarla del disco, gesto **deslizar derecha → izquierda** dentro de la cola para eliminarla, botón **Atrás** del sistema Android navegando por el historial interno de la app antes de minimizar, y **mini-player** anclado abajo (`60px`) con indicador `▲` que se expande al tocar o deslizar hacia arriba a pantalla completa.
- **Vista *Now Playing* (Skin activo):** portada protagonista centrada, versión compacta del artefacto del álbum, título + artista, scrubber táctil amplio (área táctil `>= 48dp`), controles grandes accesibles con el pulgar y pestañas inferiores (`LYRICS · LINER NOTES · UP NEXT`) abribles como *bottom sheet* con el mismo skin del álbum.
- **Segundo plano:** controles completos y carátula HD en notificación del sistema, pantalla bloqueada y metadatos AVRCP por Bluetooth vía `audio_service`.

---

## 6. Idioma de Interfaz (`ES / EN`) y Estados de Sistema

- **Bilingüe desde V1 (`es` / `en`):** selector inmediato en *Settings* (por defecto detecta idioma del sistema con respaldo en `en`). La sección principal se llama **`SHELF`** en inglés y **`COLECCIÓN`** por defecto en español, con selector en *Ajustes* para cambiar entre *Colección / Archivo / Biblioteca* o un nombre personalizado (hasta 24 caracteres). Las etiquetas cortas de diseño (*Up Next / A continuación*, *Liner Notes / Libreto*, *Lyrics / Letras*, *Gapless*) se mantienen breves para no romper botones ni barras en `360px`.
- **Estados obligatorios:**
  - *Empty (primera apertura):* lienzo limpio de galería invitando a seleccionar carpeta local de música (sin datos falsos ni pantallas saturadas).
  - *Scanning:* progreso real por carpeta/pista en barra discreta superior sin bloquear la navegación.
  - *Missing file / Error:* indicador inline en `--stateWarn` / `--stateError` con acción directa *"Re-escanear"* o *"Saltar pista"*.
