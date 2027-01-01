# Epson HX-20 para MiST, SiDi, SiDi128 y Poseidon

[English version](README.md)

El Epson HX-20 (1982), un ordenador portátil con dos CPU HD6301, una pantalla de 120x32 puntos, una unidad de
microcasete y una RAM con batería, para las placas de la familia MiST.

Es el core para Calypso de Manuel Teira
([teiram/calypso-ports](https://github.com/teiram/calypso-ports/tree/master/hx20), versión 0.4), a partir del
[core de MiSTer](https://github.com/uiterlix/MiSTeR-HX20) de uiterlix.

| | Poseidon | SiDi128 | MiST | SiDi |
|---|---|---|---|---|
| FPGA | EP4CGX150 | 10CL120 | EP3C25 | EP4CE22 |
| Vídeo | VGA 6 bits | VGA 8 bits | VGA 6 bits | VGA 6 bits |
| Audio | I2S | I2S | sigma-delta | sigma-delta |
| HDMI | – | sí, con sonido | – | – |
| Disquetera TF-20 | sí | sí | sí | sí |
| ROM opcional | sí | sí | sí | sí |
| Pantalla externa | sí | sí | sí | no cabe |
| Cintas a la vez | 2 | 2 | 1 | 1 |
| Vista del ordenador | sí | sí | – | – |

![La vista del ordenador](docs/view_computer.png)

La imagen es de 640x480 a 60 Hz (31 kHz): hace falta un monitor, no hay una de 15 kHz para una televisión.

## HDMI (SiDi128)

En la SiDi128 el core también saca la imagen por el conector HDMI (transmisor ITE IT6613), con sonido: 640x480 a 60 Hz.

- El ARM de la placa configura el transmisor por I2C 1-2 s después de cargar el core. El core espera en reset 2,5 s al
  encender (no tras el reset del OSD), para que su primera pantalla salga en la tele.
- La temporización de la imagen no cambia ni se para nunca: la tele no pierde el sincronismo con un reset ni con las
  opciones del OSD.

## Estado

Compila y cumple tiempos en las cuatro placas (MiST con Quartus 13.1, las demás con 17.0):

| | MiST | SiDi | SiDi128 | Poseidon |
|---|---|---|---|---|
| Elementos lógicos | 23.684 (96 %) | 19.481 (87 %) | 26.808 (23 %) | 25.640 (17 %) |
| Bloques de memoria M9K | 61 de 66 | 36 de 66 | 340 de 432 | 336 de 720 |
| Peor setup / hold | 4,38 / 0,15 ns | 2,76 / 0,15 ns | 3,36 / 0,10 ns | 4,09 / 0,07 ns |

Todavía sin probar en las placas. En simulación arranca el BASIC, graba y carga programas en las dos cintas y ejecuta dos de los juegos del disco.

No admite la impresora ni el puerto RS-232C.

## Uso

Hay que copiar `HX20.ROM` (en `releases/`) a la raíz de la SD. Lleva las ROM del ordenador (BASIC y monitor, 32 KB, y la de
la segunda CPU, 4 KB) y la de la TF-20 (2 KB).

La primera vez hay que inicializar el ordenador:

1. Pulsar Ctrl + Shift + 2 (CTRL y @).
2. Escribir la fecha y la hora como MMDDAAHHMMSS (primero el mes) y pulsar Enter.
3. Tras unos segundos el menú está completo: 1 para el monitor y 2 para el BASIC.

*Reset* conserva la memoria. Para conservarla también con la placa apagada, se copia `BLANK.VHD` como `HX20.VHD` a la raíz de
la SD, o se elige otro fichero con *Battery RAM*. Los cambios se guardan cada 5 segundos y al abrir el OSD, pero no mientras
se mueve una cinta.

### Cintas

Ficheros WAV (PCM, 8 o 16 bits, hasta 48 kHz) en las dos unidades del ordenador: CAS1, el casete externo, y CAS0, el
microcasete.

- **SiDi128 y Poseidon**: las dos a la vez. *Load CAS1 Tape* y *Load CAS0 or Floppy B*.
- **MiST y SiDi**: una cinta, en la unidad de *Tape Unit*.

Se escribe `LOAD "CAS1:"`, o `LOAD "CAS1:NOMBRE",R` para ejecutarlo también, y lo mismo con `CAS0:`. El ordenador pone en
marcha y para las cintas. Su posición y su duración salen en la pantalla: en verde cuando la cinta se mueve y en rojo cuando
graba. *Rewind Tape*, *Tape Back 10 s* y *Tape Forward 10 s* mueven la de CAS1, y `WIND` rebobina la de CAS0.

`SAVE "CAS1:NOMBRE"` graba encima del fichero en la posición actual. El fichero no crece: hay que usar una cinta en blanco,
como la de `BLANK.WAV.zip` (10 minutos, primero se descomprime).

### Disquetes

La TF-20 es una unidad con dos disqueteras de 5,25" y su propio ordenador con un Z80. Para usarla:

1. Se elige el disco de sistema, `TF20.IMG`, con *Floppy A*, y otro para la unidad B si se quiere. En la SiDi128 y la Poseidon
   es *Load CAS0 or Floppy B*: el firmware solo tiene cuatro ficheros a la vez, así que es un disco o una cinta, según el
   tamaño del fichero.
2. Se pone *TF-20 Floppy Unit* en On y se esperan 5 segundos.
3. Se arranca el BASIC desde el menú. Carga el Disk BASIC de la unidad A, en unos segundos.

```
FILES "A:"
LOAD "B:NOMBRE.BAS",R
SAVE "B:NOMBRE.BAS"
```

`FRMAT "B:"` borra el disco de la unidad B y lo prepara. La opción es el interruptor de la unidad: apagada, el BASIC arranca
sin los discos.

### Juegos

`GAMES.IMG` es el disco de juegos del core de MiSTer, para la unidad B: `LOAD "B:NOVA.BAS",R`.

| Juegos | Necesitan |
|---|---|
| `NOVA`, `PACLCD` | |
| `RALLY`, `ROADY`, `KMARE`, `SKOOT` | *Memory* en 32 KB |
| `PACMAN`, `TETRIS`, `TETRISG` | *External Display* activado (no en la SiDi) |

Sus teclas y sus reglas están en el [readme de ese core](https://github.com/uiterlix/MiSTeR-HX20#readme).

### Pantalla externa

*External Display* conecta al ordenador una segunda pantalla, el adaptador para una televisión, de 32x16 u 80x24 caracteres.
Se dibuja debajo del LCD, que se hace más pequeño. `SCREEN 1,0` es para texto en ella, `SCREEN 0,1` y `SCREEN 0,2` para
gráficos, y `SCREEN 0,0` vuelve al LCD. Después de cambiar la opción hace falta otro `SCREEN`.

### ROM opcional

El ordenador tiene un zócalo para una ROM de 8 KB con otro programa, como el procesador de textos SkiWriter:

1. Se pone *Memory* en *16 KB + Option ROM*. Con 32 KB el zócalo queda desconectado, como en el ordenador real.
2. Se elige el fichero con *Load Option ROM*, o se copia como `HX20.R01` a la raíz de la SD para tenerlo desde el principio.
3. Se inicializa el ordenador. Esto borra los programas de la memoria.
4. El programa sale en el menú, detrás del BASIC.

Estas ROM no están incluidas.

### Vista del ordenador (SiDi128 y Poseidon)

*View* muestra una foto del HX-20 con el LCD funcionando en su sitio, en las salidas VGA y HDMI: *Computer* es la parte
central, y *Computer 2x*, la parte del LCD al doble de tamaño. Con la pantalla externa activada la vista es siempre la
normal.

![La vista del LCD](docs/view_computer_2x.png)

## Teclado

Los símbolos están en el sitio de un teclado US. Las letras son mayúsculas, y minúsculas con Shift.

| Tecla | HX-20 |
|---|---|
| F1 a F5 | PF1 a PF5 |
| F6 | PAUSE |
| F7 | MENU |
| F8, Esc | BREAK |
| Retroceso, Supr | DEL |
| Insert | INS |
| Inicio | HOME, y CLR con Shift |
| Re Pág | SCRN |
| Bloq Num | NUM |
| Alt | GRPH |

## OSD

| Opción | Notas |
|---|---|
| Load Tape, Load CAS1 Tape | `.WAV` |
| Load CAS0 or Floppy B | `.WAV`, `.IMG`, `.DSK` (SiDi128 y Poseidon) |
| Tape Unit | la unidad de la cinta (MiST y SiDi) |
| Rewind Tape, Tape Back, Tape Forward | mueven la cinta de CAS1 |
| Tape Audio | para oír las cintas |
| Floppy A, Floppy B | `.IMG`, `.DSK`, de 327680 bytes |
| TF-20 Floppy Unit | su interruptor |
| Battery RAM | el fichero de la memoria (`.VHD`, `.RAM`) |
| External Display | 32x16 u 80x24 (no en la SiDi) |
| View | LCD, Computer o Computer 2x (SiDi128 y Poseidon) |
| Memory | 32 KB, o 16 KB con la ROM opcional. Hay que inicializar después de cambiarla |
| Load Option ROM | `.ROM`, `.BIN` |
| Country | los interruptores de los caracteres de cada país |
| Reset | reinicia el ordenador y conserva la memoria |

El LED se enciende mientras se carga un fichero, se mueve una cinta o hay algo que escribir en un disco.

## Cambios respecto al core de Calypso

- Salida HDMI en la SiDi128 (`rtl/hdmi_sidi128.sv`).
- Dos reproductores de cinta, con la macro `DUAL_TAPE`, y la vista del ordenador, con `DECK`: la foto del core de MiSTer a
  640x432 en memoria interna (`tools/mkdeck.py`). `NO_EXT_DISPLAY` quita la pantalla externa. Las macros de cada placa están en
  `boards/extra_<placa>.qsf`.
- Top de placa (`rtl/hx20_mist_top.sv`) para las cuatro placas, elegida con una macro en cada `.qsf`: reloj de 27 o 50 MHz, VGA
  de 6 u 8 bits, audio I2S o sigma-delta. Los 50 MHz son exactos en las cuatro.
- Sin la opción *Tape Input*: estas placas no tienen entrada de audio.
- `SDRAM_CLK` es el reloj de memoria invertido en el registro DDIO del pin; el controlador de la
  SDRAM (`rtl/memory.sv`) toma el dato leído en el flanco de bajada y lo registra en el siguiente
  de subida, sin más latencia. El modelo del chip en `sim/` funciona igual.
- `sim/build.sh` construye la simulación del ordenador (Verilator).
- Escritura segura en la SD (`rtl/user_io_sd.v`, `rtl/sd_mux.sv`): ninguna escritura va a una unidad sin imagen, y si cambias un disquete, una cinta o el fichero de la RAM
  mientras se está grabando, el resto no va al nuevo. En un disquete, la orden termina con error.
- `rtl/hx20_backup.sv`: el fichero de la RAM se carga aunque se cambie durante un guardado, y un reset a media carga la empieza de nuevo.

## Compilar

```
git clone --recursive https://github.com/rwmist-devel/HX20_MiST.git
```

Cada placa tiene su proyecto en `boards/<placa>/` (`hx20_<placa>.qpf`):

- Poseidon, SiDi128, SiDi: Quartus Prime Lite 17.0.
- MiST: Quartus II 13.1 (el último con Cyclone III).

Los PLL (`pll.v` de cada placa) y los
`.qsf` los genera `tools/mkall.sh`. Las restricciones de tiempos son comunes a todas las
placas (`boards/hx20.sdc`).

GitHub Actions (`.github/workflows/build.yml`) compila las cuatro placas y guarda los `.rbf`
como artefacto; una etiqueta `v*` crea además una release.

## Créditos

- **Manuel Teira (teiram)**: el core para Calypso.
- **uiterlix**: el core de MiSTer, los juegos y la foto del ordenador (GPL v3).
- **Daniel Wallner, MikeJ, Sorgelig y otros**: el T80.
- **mist-devel**: mist-modules y el firmware de MiST.

## Agradecimientos

- Al **[Retro-Wiki](https://www.retrowiki.es) FPGA-dev Team**.
- A **Ron (RetroCripta)**, por sus ideas y por probar las versiones.

## Ayuda de IA y recursos

Partes de este port se han desarrollado con la ayuda de Claude (Anthropic): código,
simulación y documentación. El acceso lo ha proporcionado
[Advanced Computer Trading, S.L.](https://www.actsl.com), que ha autorizado su publicación.
Las decisiones de diseño, la integración, las pruebas en hardware y la revisión final son
del autor.

## Licencia

Este programa es software libre: puedes redistribuirlo y/o modificarlo bajo los términos de
la Licencia Pública General GNU publicada por la Free Software Foundation, en su versión 3 o
(a tu elección) cualquier versión posterior. Ver [LICENSE](LICENSE).

Hace falta la versión 3 porque los ficheros de mist-modules son GPL v3 o posterior. El top del core
de Calypso es GPL v2 o posterior; sus demás ficheros no llevan aviso (calypso-ports no
tiene fichero LICENSE), y los de terceros mantienen sus propios avisos.
Las ROM del ordenador, en `releases/`, pertenecen a sus dueños.

## Exención de responsabilidad

Este proyecto se ofrece "tal cual", sin garantía de ningún tipo. Los autores no serán
responsables de ningún daño derivado de su uso; úsalo bajo tu propia responsabilidad.

---

Port de Shaeon (Carlos Palmero).
