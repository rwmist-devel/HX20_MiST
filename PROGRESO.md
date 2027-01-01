# Progreso: Epson HX-20 para la familia MiST

Organización: rwmist-devel. Origen: teiram/calypso-ports (commit 300d652), hx20 v0.4; submódulos HX20_MiSTer@1775a60
(uiterlix), mist-modules@d239442. No estaba para MiST ni SiDi.

## Hecho (27/12)
- 50 MHz exactos en las cuatro placas. SDRAM_CLK = reloj invertido (DDIO); el dato se toma en el flanco de bajada.
- Macros en boards/extra_<placa>.qsf: DUAL_TAPE y DECK (SiDi128, Poseidon), NO_EXT_DISPLAY (SiDi). SYNTHESIS=1 en
  todas: hx20_microcassette.sv usa $test$plusargs, que Quartus no admite.
- DUAL_TAPE: CAS1 y CAS0 a la vez. El firmware de MiST solo admite 4 imágenes: 0 = RAM con batería, 1 = CAS1,
  2 = disquete A, 3 = disquete B o cinta CAS0, por el tamaño (327680 a 328703 bytes es un disquete).
- DECK: foto de 640x432 con 256 colores en memoria interna (270 M9K), hecha con tools/mkdeck.py a partir de boot2.rom
  del core de MiSTer. No se ve con la pantalla externa activada.
- hdmi_wait: reset de 2,5 s solo al encender, en la SiDi128. La temporización del vídeo no cambia nunca.
- Sin Tape Input (no hay entrada de audio).

- La foto va en un altsyncram con rom/deck.mif: con $readmemh, Quartus 17.0 llevaba más de 30 minutos cargándola.

## Simulado (27/12, sim/build.sh, con las macros de cada placa)
- Inicialización, menú y BASIC. En el simulador las letras se teclean en minúscula: con Shift, el HX-20 las hace
  minúsculas, y "cas1:" en minúsculas no existe.
- SiDi128/Poseidon: SAVE en CAS1 y en CAS0 con las dos cintas puestas, NEW, WIND, LOAD de CAS0 y ejecución; el WAV
  grabado se vuelve a cargar por CAS1. Disquete en la ranura compartida con CAS0. Las vistas Computer y Computer 2x.
- MiST: TETRIS.BAS desde la unidad B de la TF-20, en la pantalla externa de 32x16.
- SiDi: FILES y PACLCD.BAS desde la unidad B.
- No simulado aquí: 80x24, la ROM opcional (se probó en la versión para Calypso) y FRMAT.

- Compilación (27/12, Quartus 17.0.2; MiST con 13.1.4):

| | MiST | SiDi | SiDi128 | Poseidon |
|---|---|---|---|---|
| Elementos lógicos | 23.602 (96 %) | 19.407 (87 %) | 26.614 (22 %) | 25.614 (17 %) |
| Bloques de memoria M9K | 61 de 66 | 36 de 66 | 340 de 432 | 336 de 720 |
| Peor setup / hold | 4,26 / 0,09 ns | 2,41 / 0,14 ns | 3,53 / 0,11 ns | 4,86 / 0,10 ns |

## Pendiente
- Pruebas en placa.
- MiST va muy justa: si crece el core, lo primero que se puede quitar es la pantalla externa (NO_EXT_DISPLAY).

## 1/1/2027: cambio de disco durante una escritura
- `rtl/user_io_sd.v`: el user_io de mist-modules con la lectura y la escritura de cada unidad guardadas. Una escritura en
  una unidad sin imagen, o pedida antes de montar la imagen que hay ahora, no sale hacia la tarjeta: se cambia por una
  lectura, que el firmware sí contesta, para que el controlador no se quede esperando.
- `rtl/sd_mux.sv`: una escritura que espera turno detrás de otra unidad no la ve user_io, así que se anula aquí si cambia la imagen.
- `rtl/upd765.sv` (copia del submódulo), `rtl/tf20_drive.sv`: la orden acaba con error si cambia el disquete.
- `rtl/hx20_backup.sv`: se carga el fichero de la RAM aunque se monte durante un guardado, y un reset a media carga la repite.
- Simulado con sim/sd/run.sh (el controlador y user_io_sd con un firmware inventado, cambios de disco y resets al azar):
  bloques escritos en el disco que no era, 37 en 2 pasadas con el core anterior; ninguno en 4 pasadas con este, y sin bloqueos. Además, sim/tf20.sh
  con el disco de sistema de la TF-20: FORMAT de un disco, sin fallos.
- Sin probar en placa.
- Compilación (1/1/2027, Quartus 17.0.2; MiST con 13.1.4):

| | MiST | SiDi | SiDi128 | Poseidon |
|---|---|---|---|---|
| Elementos lógicos | 23.684 (96 %) | 19.481 (87 %) | 26.808 (23 %) | 25.640 (17 %) |
| Bloques de memoria M9K | 61 de 66 | 36 de 66 | 340 de 432 | 336 de 720 |
| Peor setup / hold | 4,38 / 0,15 ns | 2,76 / 0,15 ns | 3,36 / 0,10 ns | 4,09 / 0,07 ns |
