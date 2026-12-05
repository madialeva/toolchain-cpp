# Design

## Context

- **El compilador nativo hoy:**
  - `components/gcc.sh` compila GCC 16.2.0 en `software/gcc-16.2.0`, en 55 minutos y con 11 GB de disco en el pico.
  - `lib/common.sh` define `GCC_DIR` y `gcc_installed`, que también da por instalado un enlace a un GCC de la misma versión. También define `use_native_gcc`, que hace `require gcc` y calcula `LIBSTDCXX_DIR`, y `cmake_native`, que añade `-Wl,-rpath,$LIBSTDCXX_DIR`.
  - Lo usan `qt-static` (con su propio run path), `libpq-static` (`CC`), `libpqxx`, `cpp-httplib` y `protobuf` (`cmake_native`), y `gcc-mingw` (`build_cc`).
  - En `install.sh`, seis componentes necesitan `gcc`.
- **El toolset en Oracle Linux 9.9** (máquina de desarrollo):
  - `gcc-toolset-16-gcc-c++` 16.2.1-1.2.el9_9: una instantánea de la rama gcc-16 del 7 de agosto de 2026, posterior a 16.2.0. Trae binutils 2.46 y está en `/opt/rh/gcc-toolset-16/root/usr`.
  - Está configurado con `--with-gcc-major-version-only` (`-dumpversion` da `16`), `--with-arch_64=x86-64-v2`, `--enable-cet` (`-fcf-protection=full` por defecto), multilib y sin PIE por defecto.
  - Su driver encuentra su `as` y su `ld` en `libexec/gcc/x86_64-redhat-linux/16`, sin activar el toolset.
  - Su `libstdc++.so` es un script del enlazador: `INPUT(/usr/lib64/libstdc++.so.6 -lstdc++_nonshared AS_NEEDED(...))`. Lo que es más nuevo que la `libstdc++` del sistema (`GLIBCXX_3.4.29`) va estático en el ejecutable.
  - Ningún paquete trae `libstdc++exp.a`.
- **Comprobado con el toolset:**
  - Compila a `-O0` y `-O2`, desde `env -i PATH=/usr/bin:/bin`, un programa en C++26 que usa:
    - la reflexión (`template for` y splices);
    - `std::print`, `std::format`, `std::generator`, `std::expected`, `std::flat_map`, `std::inplace_vector` y `std::ranges::to`;
    - `std::jthread` con `thread_local` y excepciones;
    - las zonas horarias de `<chrono>`.
  - El ejecutable funciona. Necesita `libstdc++.so.6` hasta `GLIBCXX_3.4.29` y no tiene run path.
  - `std::stacktrace` y `-fcontracts` no enlazan: piden `-lstdc++exp`. El GCC 16.2.0 de GNU también lo necesita para `std::stacktrace`, pero lo trae.
- **Lo instalado hoy depende del GCC compilado:**
  - `protoc` y las herramientas del Qt estático tienen run path a `software/gcc-16.2.0/lib64`. `protoc` necesita `GLIBCXX_3.4.35`.
  - En `gcc-16.2.0-mingw`, `libcc1.so` y sus plugins también lo tienen.
  - El kit de Qt de escritorio (aqt) necesita `GLIBCXX_3.4.29`.
- **La imagen `oraclelinux:9`:** es Oracle Linux 9.9.
  - En `ol9_appstream` trae el mismo `gcc-toolset-16-gcc-c++` 16.2.1-1.2.el9_9, CMake 3.31.8, git y zlib-devel.
  - `ninja-build` solo está en `ol9_codeready_builder`, que viene desactivado.
  - No trae make, xz ni bzip2.
- **Los proyectos:**
  - Los presets de guita y gambasse nombran `software/gcc-16.2.0/bin/g++`.
  - Su CI usa `gcc:16.2.0-trixie` con el enlace.
  - guita añade a su run path de build el directorio de `libstdc++` y exige `-freflection`.
  - Ninguno usa `std::stacktrace` ni contratos.

## Goals / Non-Goals

**Goals:**
- Que ningún componente compile GCC nativo, y que todo lo nativo se compile con el toolset del sistema, sin activarlo y sin run path.
- El mismo paquete del compilador en local y en el CI.
- Que guita y gambasse sigan compilando en local con 0.2.0 mientras no migren.

**Non-Goals:**
- **Cambiar guita y gambasse:** presets, CI y el run path de guita. Cada proyecto lo hace en su propio cambio al pasar a 0.3.0.
- **Otras distribuciones u otro GCC nativo** (Debian, el GCC de GNU). Los componentes suponen EL9 con el toolset.
- **`std::stacktrace` y los contratos de C++26**, que necesitan `libstdc++exp.a`.
- **Compilar el cruzado desde las fuentes de Red Hat** (16.2.1), o cambiar sus opciones (como `--disable-libcc1`).
- **Borrar `software/gcc-16.2.0`**: se borra a mano cuando los dos proyectos estén en 0.3.0.

## Decisions

### 1. El toolset por su ruta, comprobado antes de descargar

- **`versions.sh`** tiene `GCC_TOOLSET="${GCC_TOOLSET:-16}"`, la versión mayor del toolset.
- **`lib/common.sh`** define `NATIVE_GCC_DIR=/opt/rh/gcc-toolset-$GCC_TOOLSET/root/usr`.
- **`use_native_gcc` sustituye a `require gcc`.** Comprueba que `bin/gcc` y `bin/g++` existen y que `g++ -dumpversion` es `$GCC_TOOLSET`. Si no, falla con `dnf install gcc-toolset-16-gcc-c++` (como root). Cada componente nativo lo llama al principio de `install`, antes de descargar nada.
- **Desaparecen** `GCC_DIR`, `gcc_installed` y `components/gcc.sh`.

Se usa por su ruta absoluta, sin `scl enable` ni `source .../enable`. El driver encuentra solo sus binutils, y `enable` cambiaría `LD_LIBRARY_PATH` y `PKG_CONFIG_PATH` en los builds de los componentes.

Solo se exige la versión mayor. `dnf update` cambiará la menor (16.2.1, 16.3.1, ...), que mantiene el ABI de GCC 16. Exigir la exacta rompería cada actualización del sistema sin que nada instalado deje de servir.

Alternativas descartadas:
- **Seguir compilando GCC**, que es lo que se quiere dejar.
- **Un componente `gcc` que solo enlaza `software/gcc-16`** al toolset en local y al GCC de la imagen en el CI. El CI usaría el GCC de GNU, con su propia `libstdc++`, y no el de local. Lo descartó el mantenedor.
- **Una variable para usar cualquier GCC.** Que lo compilado no necesite run path depende del modelo de `libstdc++` del toolset (decisión 2). Con otro GCC haría falta otra vez.

### 2. Sin run path: la `libstdc++` del sistema más la parte estática del toolset

Con el script del enlazador del toolset, cada ejecutable enlaza la `libstdc++.so.6` del sistema y lleva dentro, de `libstdc++_nonshared.a`, lo que es más nuevo. Así que:
- **`cmake_native` y `qt-static`** dejan de pasar `-Wl,-rpath`, y `LIBSTDCXX_DIR` desaparece.
- **`protoc` y las herramientas del Qt estático** arrancan en cualquier EL9 sin depender de ningún prefijo.
- **Los ejecutables de los proyectos, el Qt de escritorio y sus librerías** comparten la `libstdc++` del sistema, la que ese kit ya exige.
- **`-static-libstdc++`**, el que usa guita en sus builds estáticos, sigue funcionando: el toolset trae `libstdc++.a`.

### 3. Las opciones por defecto del toolset se quedan

Lo que se compila sale para x86-64-v2, con CET. No se fuerza `-march=x86-64`, por tres motivos:
- EL9 ya exige x86-64-v2, que tiene cualquier CPU x86-64 desde 2009.
- El código de los proyectos, compilado con el mismo compilador, sale igual.
- Bajar la base obligaría a poner opciones en cada componente y en cada proyecto.

Esto se documenta en `docs/toolchain.md` junto con lo que falta: `libstdc++exp.a`, y con ella `std::stacktrace` y los contratos.

### 4. `gcc-mingw`: GCC 16.2.0 de GNU, compilado con el toolset

- **`GCC_VERSION` sigue en 16.2.0.** El prefijo `gcc-16.2.0-mingw`, su `toolchain.cmake` y `patches/gcc-16.2.0-mingw-stdexcept.patch` no cambian.
- **En el script**, `require gcc` pasa a ser `use_native_gcc`, y `build_cc` usa `NATIVE_GCC_DIR`.
- **No se usa 16.2.1 para el cruzado.** Red Hat no lo publica como release de GNU, con tarball firmado. Los dos compiladores comparten la versión mayor, que es lo que fija el lenguaje y la librería que ven los proyectos. La spec pasa de "la misma versión" a "la misma versión mayor".
- **Hay que recompilarlo**, aunque el prefijo no cambie de nombre: su `libcc1` apunta hoy a `software/gcc-16.2.0/lib64`. La spec añade que nada de su prefijo tenga run path fuera de él, y eso se comprueba.

### 5. `install.sh` y `versions.sh` sin el componente `gcc`

- **`install.sh`:** `gcc` sale de `COMPONENTS`, de `VERSIONS` y de `NEEDS`. `gcc-mingw`, `qt-static`, `libpq-static`, `libpqxx`, `cpp-httplib` y `protobuf` ya no necesitan otro componente.
- **`./install.sh gcc`** falla como cualquier nombre desconocido, antes de instalar nada.
- **`--list`** ya no muestra el compilador nativo.
- **`versions.sh`:** el comentario de `GCC_VERSION` dice que es el GCC de `gcc-mingw`, y el ejemplo de la cabecera deja de nombrar el componente `gcc`.

No se añade un mensaje especial para `gcc`. Los componentes ya dicen qué paquete falta cuando lo necesitan, y el CHANGELOG y la documentación explican el cambio.

### 6. El CI en `oraclelinux:9`

El trabajo `install` pasa a `container: oraclelinux:9`, con estos pasos:
1. `dnf install` de git, antes del checkout, para que sea un clon de verdad.
2. El checkout.
3. Con `versions.sh` cargado, `dnf install --enablerepo=ol9_codeready_builder` de `gcc-toolset-$GCC_TOOLSET-gcc-c++`, cmake, ninja-build, zlib-devel y lo que necesiten los componentes de prueba (tar, gzip, ...). La versión mayor sale de `versions.sh` y no se repite en el workflow.
4. `./install.sh cpp-httplib buf`.
5. La segunda ejecución, que no instala nada.

Desaparecen los pasos que comparaban el GCC de la imagen con `versions.sh` y lo enlazaban: lo comprueba `use_native_gcc`. La etiqueta `9` sigue a la última 9.x, igual que la máquina local con `dnf update`. Los pasos se prueban antes en local con Docker.

El README y `docs/toolchain.md` §3 documentan lo mismo para los proyectos:
- el contenedor `oraclelinux:9`, con el toolset y los paquetes de sus componentes;
- los presets con `/opt/rh/gcc-toolset-16/root/usr/bin/g++`;
- la caché de `software/` entera, ya sin el enlace que excluir.

### 7. Versión 0.3.0 y el ciclo

- **El ciclo:** `develop/v0.3.0` sale de la etiqueta `v0.2.0` con un commit `Start the 0.3.0 cycle` que pone `VERSION` en 0.3.0, como en 0.2.0. Hace falta la confirmación del usuario, porque va fuera de los grupos de tareas.
- **El CHANGELOG**, en `[Unreleased]`:
  - **Changed:** el compilador nativo es el toolset, lo compilado ya no lleva run path, y el CI se ejecuta en Oracle Linux 9;
  - **Removed:** el componente `gcc` y su prefijo.

### 8. Regenerar todo el software en su sitio

Cuando los scripts estén listos, se borran todos los prefijos de `software/` y `software/src` menos `gcc-16.2.0`, y se instalan todos los componentes, uno a uno y en el orden de `install.sh`. Se mide el tiempo de cada uno y el pico de disco, para `docs/toolchain.md`.

- **En su sitio y no en otro `SOFTWARE_DIR`:** lo compilado lleva rutas absolutas (los `.la`, el run path de `pg_config`), así que no se puede mover, y `software/` es lo que usan los proyectos.
- **Sin `software/src`:** todas las descargas se vuelven a comprobar, y ningún árbol de fuentes arrastra objetos del compilador anterior.
- **`gcc-16.2.0` se queda**, fuera de cualquier componente. guita y gambasse en 0.2.0 lo nombran en sus presets, y seguirán enlazando las librerías estáticas compiladas con el toolset. Esas librerías piden símbolos de la `libstdc++` del sistema o de `libstdc++_nonshared.a`, y la `libstdc++` completa de GCC 16.2.0 los tiene todos. Se comprueba compilando guita con sus presets de hoy y con el toolset en su lugar.

## Risks / Trade-offs

- [`dnf update` cambia la versión menor del toolset sin que nada lo detecte] → El ABI se mantiene dentro de GCC 16, y lo instalado sigue sirviendo. Para recompilar con el nuevo, se borran los prefijos y se instalan de nuevo.
- [La imagen `oraclelinux:9` avanza con cada 9.x] → Es lo mismo que pasa en local. Un CI que falla tras una actualización lo deja a la vista.
- [Los ejecutables autocontenidos exigen x86-64-v2] → Lo exige ya EL9 y lo tiene cualquier CPU desde 2009. Se documenta (decisión 3).
- [Sin `libstdc++exp.a` no hay `std::stacktrace` ni contratos] → Ningún proyecto los usa. Se documenta, y si hacen falta irán en un cambio propio.
- [El nativo (16.2.1 de Red Hat) y el cruzado (16.2.0 de GNU) no son el mismo parche] → Comparten la versión mayor y el lenguaje. La comprobación de `gcc-mingw` cubre lo suyo, y el parche de su bug 125151 sigue atado a 16.2.0.
- [La ruta `/opt/rh/gcc-toolset-16` está escrita en los presets de los proyectos] → Es la convención de los toolsets en todos los EL9. Una versión mayor nueva cambiaría esa ruta y `GCC_TOOLSET` a la vez, y sería un MAJOR.
- [Instalar el toolset necesita root] → Igual que CMake, Ninja o los `-devel`. El repositorio sigue sin ejecutar nada como root y sin escribir fuera de `SOFTWARE_DIR`.
- [La regeneración tarda más de una hora, con unos 40 GB de pico] → Se ejecuta en segundo plano. La máquina tiene 153 GB libres.

## Migration Plan

1. **El ciclo:** con la confirmación del usuario, `develop/v0.3.0` desde `v0.2.0`, con `VERSION` en 0.3.0. El usuario la sube y la hace rama por defecto en GitHub.
2. **El seguimiento:** el issue del cambio, la carpeta renombrada a `is11-gcc-toolset` y la rama `change/is11-gcc-toolset`.
3. **Los grupos de tareas:** los scripts, el CI y la documentación, y al final la regeneración del software.
4. **En los proyectos,** al pasar a 0.3.0:
   - el compilador de los presets;
   - el CI en `oraclelinux:9`;
   - la clave de la caché;
   - guita puede quitar su run path a `libstdc++`.

   Cuando los dos estén en 0.3.0, `rm -rf software/gcc-16.2.0`.
5. **Vuelta atrás:** los proyectos siguen fijando `v0.2.0`, cuyo CI no cambia. En local, el software regenerado sigue sirviendo con el GCC viejo (decisión 8), y `v0.2.0` puede compilar su `gcc` otra vez.
6. **Al archivar:** se actualiza el Purpose de `compilador-nativo` y de `integracion-continua` en `openspec/specs/`, porque hablan del GCC compilado desde las fuentes y de la imagen oficial de GCC.
