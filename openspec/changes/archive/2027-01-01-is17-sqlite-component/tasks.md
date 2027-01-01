# Tasks

## 1. El componente y su documentación

- [x] 1.1 Añadir a `versions.sh` la versión, el año y la suma (decisión 1), el componente a `install.sh`, y `components/sqlite.sh` (decisiones 2 y 3). Verificar:
  - que se instala desde cero, que `sqlite3 --version` da la 3.55.0 y que `ldd` no le encuentra ni zlib ni readline;
  - que una segunda ejecución no instala nada, y que `--list` y `--dry-run` lo muestran;
  - que con un tarball alterado, en un `SOFTWARE_DIR` de `tmp/`, falla antes de compilar y nombra el fichero;
  - que un proyecto de CMake con su prefijo lo encuentra antes que el del sistema, enlaza y lee las opciones de la decisión 3;
  - que se instala en un contenedor `oraclelinux:9` con el GCC del toolset enlazado, como en el CI de los proyectos;
  - que `scripts/check-scripts.sh` no da avisos.
- [x] 1.2 Documentarlo en `docs/toolchain.md` (§1.4, §2.7, §3 y §4), el README, AGENTS.md y el CHANGELOG, con la posibilidad de fijar un commit (decisión 4). Verificar que las rutas, las versiones y los requisitos coinciden con los scripts.

## 2. Verificación

- [x] 2.1 El usuario hace push de la rama y el CI pasa.
- [x] 2.2 El usuario revisa el cambio y da el visto bueno.
