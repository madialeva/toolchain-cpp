# Design

## Context

- **La distribución oficial** es un tarball, `sqlite-autoconf-<número>.tar.gz`, con SQLite entero en un fichero C (`sqlite3.c`), la orden (`shell.c`), las cabeceras y un `configure`. sqlite.org no lo firma: publica su SHA3-256 en la página de descargas, que solo lista la última versión. La URL lleva el año de la publicación.
- **Su `configure`** enlaza zlib y readline si encuentra sus ficheros de desarrollo (comprobado con zlib en esta máquina). AGENTS.md pide que el resultado no dependa de lo que haya instalado.
- **Quién lo usa:** Esmorga, que enlaza la librería en un servidor y en un cliente de Qt, los dos en C++.

## Goals / Non-Goals

**Goals:**
- Un componente `sqlite` con las mismas garantías que los demás: descarga comprobada, opciones fijadas, instalación repetible y sin root.
- Que `find_package(SQLite3)` de CMake lo encuentre antes que el del sistema, con su prefijo en `CMAKE_PREFIX_PATH`.

**Non-Goals:**
- SQLite para Windows (`sqlite-mingw`) y para WebAssembly.
- Las extensiones opcionales de la librería (búsqueda de texto, R-Tree, ICU) y la edición de línea en la orden. Se añadirán cuando un proyecto las necesite.
- Publicar una versión.

## Decisions

### 1. El tarball oficial, con su SHA3-256 fijado en `versions.sh`

`versions.sh` gana `SQLITE_VERSION`, `SQLITE_YEAR` y `SQLITE_SHA3_256`, que cambian juntos. El componente compara el tarball con esa suma (`openssl dgst -sha3-256`) antes de compilar o borrar nada. Está fijada, y no se descarga cada vez, porque la página de descargas deja de listarla en cuanto sale otra versión.

Alternativas descartadas:
- **La etiqueta de la versión en el espejo oficial de GitHub**, como las demás librerías: trae el código sin unir, y `sqlite3.c` habría que generarlo.
- **Fijar un SHA-256**, que no necesita `openssl`: no es la suma que publica sqlite.org, así que nadie podría compararla con la web.

### 2. Dos compilaciones directas, sin `configure`

La librería es `sqlite3.c` compilado con `-fPIC`; la orden, `shell.c` y `sqlite3.c` en un ejecutable. Es la forma de compilar que documenta SQLite, no necesita `make`, y nada de lo instalado en el sistema cambia el resultado. Van a la vez, porque cada una compila SQLite entero: unos 40 segundos en total.

La orden lleva su propia copia de SQLite, como hace el `configure` oficial, porque activa opciones que la librería no tiene, como la que necesita `.recover` para rescatar una base de datos dañada.

*Alternativa*: el `configure` con las variables de su `Makefile` cambiadas a mano para quitar zlib. Depende de nombres internos que cambian entre versiones.

### 3. Opciones

En la librería y en la orden:
- **las que pone el `configure` oficial**: modo multihilo (`SQLITE_THREADSAFE=1`), funciones matemáticas y percentiles;
- **`SQLITE_DQS=0`**, que SQLite recomienda y su orden ya trae: una columna mal escrita entre comillas dobles es un error, y no un texto;
- **`HAVE_FDATASYNC=1`**: confirma en el disco con `fdatasync`, que da la misma garantía sin escribir además la fecha del fichero. En la máquina de desarrollo son unas 750 transacciones por segundo en lugar de 195 cuando el fichero WAL se reutiliza, y 195 con los dos mientras crece;
- **`HAVE_GMTIME_R=1` y `HAVE_LOCALTIME_R=1`**: las fechas, con las funciones seguras entre hilos.

En la orden, además, las que le pone el `configure` oficial, menos zlib.

### 4. Sin publicar una versión

El componente entra en `develop/v0.4.0`. Según AGENTS.md, añadir un componente es una versión MINOR, y la 0.4.0 en desarrollo ya lo es respecto a la 0.3.0. Esmorga no espera a que se publique: fija el commit que trae el componente y pasará a la etiqueta cuando exista. Como aquí se fusiona sin *squash*, ese commit no desaparece. Se documenta en `docs/toolchain.md` (§3) y en AGENTS.md.

## Risks / Trade-offs

- [Subir de versión son tres variables en lugar de una] → están juntas y con un comentario que lo dice; si no se cambian las tres, la descarga o la suma fallan.
- [sqlite.org no responde] → la instalación falla sin dejar nada a medias, y el tarball ya descargado se conserva, como en los demás componentes.
