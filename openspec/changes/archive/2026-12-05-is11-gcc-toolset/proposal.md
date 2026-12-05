# Proposal

## Why

El componente `gcc` compila GCC 16.2.0 desde las fuentes de GNU porque Enterprise Linux 9 no tenía un GCC 16: es casi una hora de bootstrap y 11 GB de disco, y hay que repetirlo con cada versión. Oracle Linux 9.9 trae ya `gcc-toolset-16` (GCC 16.2.1 de Red Hat, con binutils 2.46), instalado en la máquina de desarrollo, y la imagen `oraclelinux:9` trae exactamente el mismo paquete. Compilar el compilador ya no aporta nada, y el del sistema tiene además una ventaja: su `libstdc++` enlaza con la del sistema más una parte estática, así que lo compilado con él no necesita el run path que hoy llevan `protoc`, las herramientas del Qt estático y los ejecutables de los proyectos.

## What Changes

- **BREAKING** — **El compilador nativo es el `gcc-toolset-16` del sistema.** Se quita el componente `gcc` (`components/gcc.sh`) y su prefijo `software/gcc-16.2.0`. Los componentes que compilan en nativo (`qt-static`, `libpq-static`, `libpqxx`, `cpp-httplib`, `protobuf` y el propio `gcc-mingw`) lo usan por su ruta, `/opt/rh/gcc-toolset-16/root/usr/bin`, sin activar el toolset. Antes de descargar nada comprueban que está instalado y que es GCC 16. Si no lo está, fallan nombrando el paquete que hay que instalar.
- **Sin run path a `libstdc++`.** Lo compilado con el toolset solo necesita la `libstdc++` del sistema (`GLIBCXX_3.4.29`, la misma que exige el kit de Qt de escritorio). `cmake_native` y `qt-static` dejan de añadir el run path.
- **`gcc-mingw` sigue igual por fuera.** Sigue siendo GCC 16.2.0 de GNU en `software/gcc-16.2.0-mingw`, pero lo compila el toolset y deja de necesitar el componente `gcc`. Hoy su `libcc1` tiene un run path al GCC compilado, que va a desaparecer.
- **El CI se ejecuta en `oraclelinux:9`.** La instalación de prueba deja la imagen `gcc:16.2.0-trixie` y el enlace del GCC de la imagen. Instala con `dnf` el toolset y los paquetes que necesita: el mismo compilador en local y en el CI.
- **BREAKING** — **Los proyectos cambian presets y CI.** Los presets nombran `/opt/rh/gcc-toolset-16/root/usr/bin/g++`, y el CI de los proyectos pasa a `oraclelinux:9` con el toolset. El README y `docs/toolchain.md` (§3) lo documentan.
- **`versions.sh`** fija la versión mayor del toolset (`GCC_TOOLSET=16`). `GCC_VERSION` queda solo para `gcc-mingw`.
- **Versión 0.3.0.** Se abre el ciclo en `develop/v0.3.0`, desde la etiqueta `v0.2.0`.
- **Todo el software se regenera con el toolset.** Se instalan todos los componentes desde cero, midiendo tiempos y disco para `docs/toolchain.md`. El `software/gcc-16.2.0` actual se conserva fuera de cualquier componente, para que guita y gambasse sigan compilando en local hasta que pasen a 0.3.0. Después se borra a mano.

## Capabilities

### New Capabilities

Ninguna.

### Modified Capabilities

- `compilador-nativo`: el GCC nativo pasa de compilarse desde las fuentes de GNU a ser el `gcc-toolset` del sistema. Se comprueba antes de compilar y lo compilado no necesita run path.
- `compilador-cruzado`: lo compila el GCC del sistema, y su versión pasa de ser la misma que la del nativo a ser de la misma versión mayor. Nada de su prefijo depende de otro prefijo.
- `integracion-continua`: la instalación de prueba se hace en un contenedor de Oracle Linux 9 con el toolset, en lugar de en la imagen oficial de GCC.
- `instalacion`: un proyecto nombra el compilador nativo del sistema por su ruta, y su CI usa el mismo sistema y el mismo compilador que en local.

## Impact

- **Se borra:** `components/gcc.sh`.
- **Se modifican:** `versions.sh`, `install.sh`, `lib/common.sh`, `components/gcc-mingw.sh`, `qt-static.sh`, `libpq-static.sh`, `libpqxx.sh`, `cpp-httplib.sh` y `protobuf.sh`, `.github/workflows/ci.yml`, `docs/toolchain.md`, el README, AGENTS.md, el CHANGELOG y `VERSION`.
- **Dependencias del sistema:** pasa a hacer falta `gcc-toolset-16-gcc-c++` (que instala root con `dnf`), en lugar de un compilador de C++ para compilar GCC. Desaparecen los requisitos propios de compilar GCC (m4, 11 GB de disco, una hora de bootstrap).
- **Proyectos:** guita y gambasse tienen que cambiar sus presets y su CI para pasar a 0.3.0. Ese cambio va en cada proyecto, no aquí. Mientras fijen 0.2.0, nada cambia para ellos.
- **Lo compilado:** se generan para x86-64-v2 (la base de EL9 y la opción por defecto del toolset), con la protección CET, y solo dependen de la `libstdc++` del sistema. `std::stacktrace` y los contratos de C++26 no enlazan con el toolset, porque Red Hat no distribuye `libstdc++exp.a`. Ningún proyecto los usa hoy.
- **Versión:** 0.3.0, que rompe la compatibilidad con 0.2.0: se quita un componente y su prefijo.
