# Tasks

## 1. El compilador nativo del sistema

- [x] 1.1 Poner `GCC_TOOLSET` en `versions.sh`, y `NATIVE_GCC_DIR` y el nuevo `use_native_gcc` en `lib/common.sh`. `cmake_native` deja el run path, y se quitan `GCC_DIR`, `gcc_installed` y `components/gcc.sh` (decisiones 1 y 2). Quitar `gcc` de `install.sh` (decisión 5). Verificar:
  - que `scripts/check-scripts.sh` termina sin avisos;
  - que `./install.sh --list` no muestra `gcc`, y que `./install.sh --dry-run qt-static` solo planea `qt-static`;
  - que `./install.sh gcc` falla como nombre desconocido, sin instalar nada;
  - que, con un `SOFTWARE_DIR` vacío de `tmp/` y `GCC_TOOLSET=99`, `components/cpp-httplib.sh` falla nombrando `gcc-toolset-99-gcc-c++` sin haber descargado nada.
- [x] 1.2 Pasar a `use_native_gcc` y a `NATIVE_GCC_DIR`, sin run path, `qt-static`, `libpq-static`, `libpqxx`, `cpp-httplib` y `protobuf`, con sus comentarios. Verificar:
  - que no queda ninguna referencia a `GCC_DIR`, `LIBSTDCXX_DIR` ni `require gcc`;
  - que en un `SOFTWARE_DIR` vacío de `tmp/` se instalan `protobuf` y `libpq-static` desde una shell con el `gcc` del sistema y el `gcc-toolset-14` activado delante en el PATH;
  - que `protoc --version` da 36.2 desde `env -i`, sin run path, y que su `.comment` es del GCC 16.2.1 de Red Hat;
  - que `pg_config --cc` nombra el `gcc` del toolset;
  - después, se borra ese directorio.
- [x] 1.3 Pasar `gcc-mingw` a `use_native_gcc` y a `NATIVE_GCC_DIR` (decisión 4), con sus comentarios. Verificar, en un `SOFTWARE_DIR` de `tmp/` con enlaces a los tarballs de `software/src` (sus firmas se descargan y se comprueban igual):
  - que se instala y que su comprobación pasa con Wine, a `-O2` y a `-O0`;
  - que `x86_64-w64-mingw32-g++ --version` da 16.2.0;
  - que ningún ELF del prefijo tiene run path fuera de él, y que `libcc1.so` arranca con la `libstdc++` del sistema;
  - que el `.comment` de `cc1plus` es del GCC 16.2.1 de Red Hat;
  - después, se borra ese directorio, y se anotan el tiempo y el pico de disco.
- [x] 1.4 Documentar el compilador nativo:
  - **`docs/toolchain.md`:**
    - §1.1, §1.3 y §1.4;
    - §1.5 pasa a describir el toolset: la ruta, la comprobación, que no hay run path, las opciones por defecto x86-64-v2 y CET, y que falta `libstdc++exp.a`;
    - §2.1 `gcc` se quita, y se renumeran las secciones y sus referencias;
    - §2.2 `gcc-mingw`, §2.4, §2.7 y §4.
  - **AGENTS.md:** Project, los principios del run path, Repository layout y los paquetes de Local environment.
  - **README:** la tabla, Getting started y lo que hay que instalar.
  - **CHANGELOG:** las entradas Changed y Removed en `[Unreleased]`.

  Verificar:
  - que no quedan `software/gcc-16.2.0`, `./install.sh gcc` ni run paths a `libstdc++`, salvo en el changelog de versiones anteriores y en las secciones de uso desde un proyecto (el README y §3), que reescribe la tarea 2.2;
  - que los comandos documentados funcionan tal como están escritos.

## 2. El CI en Oracle Linux 9 y el uso desde los proyectos

- [x] 2.1 Pasar el trabajo `install` de `.github/workflows/ci.yml` a `container: oraclelinux:9` (decisión 6): `dnf install` de git, el checkout, los paquetes con `GCC_TOOLSET` de `versions.sh` y CodeReady Builder, y la instalación con su segunda ejecución. Quitar los pasos de la imagen de GCC y actualizar el comentario de cabecera. Verificar:
  - que el YAML es válido;
  - que los mismos pasos, ejecutados en local con Docker en `oraclelinux:9` sobre una copia del repositorio, instalan `cpp-httplib` y `buf`, y que la segunda ejecución no instala nada.
- [x] 2.2 Documentar el uso desde un proyecto en el README y en `docs/toolchain.md` §3 (decisión 6), con el CHANGELOG:
  - presets con `/opt/rh/gcc-toolset-16/root/usr/bin/g++`;
  - el CI en `oraclelinux:9` con `dnf install` del toolset y de los paquetes de los componentes;
  - la caché de `software/` sin excluir nada.

  Verificar:
  - que el ejemplo de CI del README, ejecutado en local con Docker en `oraclelinux:9` (`dnf install`, repositorio de CodeReady Builder e `install.sh`), instala sus componentes;
  - que la ruta del compilador de los presets existe en la máquina de desarrollo.

## 3. Regenerar todo el software

- [x] 3.1 Borrar de `software/` todos los prefijos y `src/`, menos `gcc-16.2.0`. Después, instalar los dieciséis componentes desde cero, uno a uno en el orden de `install.sh` y en segundo plano, midiendo el tiempo de cada uno y el pico de disco (decisión 8). Verificar:
  - que `./install.sh --list` los da todos por instalados;
  - que una segunda ejecución con todos no instala nada.
- [x] 3.2 Comprobar lo instalado:
  - las versiones de `--list`, de `protoc`, `pg_config`, `buf` y el `g++` cruzado;
  - que ningún ELF de `software/`, salvo `gcc-16.2.0`, tiene run path a una `libstdc++` ni a `gcc-16.2.0`;
  - que `protoc` y las herramientas del Qt estático arrancan desde `env -i`;
  - que `components/gcc-mingw.sh --check` pasa con Wine;
  - que el toolset compila y ejecuta un programa en C++26 con reflexión, sin run path.
- [x] 3.3 Comprobar los proyectos sin tocar sus repositorios, con directorios de build en `tmp/` que después se borran:
  - guita se compila con sus presets `native`, `static` y `windows` de hoy (con `software/gcc-16.2.0`) y con el preset `native` cambiando el compilador por el del toolset, y pasa sus tests si los tiene;
  - el `.exe` de `windows` importa solo DLLs de Windows según la comprobación de guita (`scripts/build-windows.sh --check <exe>`), y no usa el TLS emulado. `components/gcc-mingw.sh --check <exe>` no sirve aquí: solo admite las DLLs del runtime de C, y una aplicación Qt importa muchas más de Windows;
  - gambasse se compila con su preset nativo y el compilador del toolset, y pasa sus tests.
- [x] 3.4 Poner en `docs/toolchain.md` los tiempos y el disco medidos en 3.1 para `gcc-mingw`, `qt-static`, `qt-mingw`, las librerías y los componentes para Windows. Verificar que coinciden con las mediciones.

## 4. Verificación

- [x] 4.1 El usuario sube la rama, y el CI pasa con la instalación de prueba en `oraclelinux:9`.
- [x] 4.2 El usuario revisa el cambio y da el visto bueno.

## Workflow follow-up

- Antes del grupo 1, con la confirmación del usuario:
  - abrir `develop/v0.3.0` desde `v0.2.0` con `VERSION` en 0.3.0 (`Start the 0.3.0 cycle`);
  - crear el issue (#11);
  - renombrar esta carpeta a `is11-gcc-toolset`;
  - crear la rama `change/is11-gcc-toolset`.
- Al archivar:
  - sincronizar las specs;
  - actualizar el Purpose de `compilador-nativo` y de `integracion-continua`;
  - mover el cambio a `archive/`;
  - revisar los Non-Goals para los issues de seguimiento. La migración de guita y gambasse se propone en sus repositorios, con la confirmación del usuario.
- Cuando guita y gambasse estén en 0.3.0, borrar a mano `software/gcc-16.2.0`.
