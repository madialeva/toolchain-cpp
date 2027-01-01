# Proposal

## Why

Esmorga, un proyecto nuevo, guarda sus datos en SQLite. Necesita la librería, para enlazarla, y la orden `sqlite3`, para mirar los datos. La de Oracle Linux 9 no sirve: es la 3.34.1, que no tiene tablas `STRICT` ni `RETURNING` y arrastra un fallo que puede corromper una base de datos en modo WAL, corregido en la 3.51.3. Las librerías de los proyectos salen de este repositorio, y SQLite no está.

## What Changes

- **Componente `sqlite`**: SQLite 3.55.0, la librería estática y la orden `sqlite3`, en `software/sqlite-3.55.0`, compiladas con el GCC nativo desde el tarball oficial, comprobado con la suma que publica sqlite.org.
- **Fijar un commit**: se documenta que un proyecto que necesita algo ya fusionado y sin publicar puede fijar un commit de la rama de desarrollo hasta la siguiente etiqueta.
- **Documentación**: `docs/toolchain.md`, README, AGENTS.md y CHANGELOG.

Quedan fuera SQLite para Windows y para WebAssembly: ningún proyecto los necesita todavía.

## Capabilities

### New Capabilities

Ninguna.

### Modified Capabilities

- `librerias`: se añade SQLite, la librería y la orden.

## Impact

- **Ficheros nuevos:** `components/sqlite.sh`.
- **Modificados:** `versions.sh`, `install.sh` y la documentación.
- **Componentes y proyectos:** ninguno de los que hay cambia, ni lo que instalan. guita y gambasse siguen en la v0.3.0.
- **Dependencias del sistema:** la orden `openssl`, que trae Oracle Linux 9, para la suma SHA3-256.
- **Versión:** sin cambio. El componente entra en la 0.4.0, que está en desarrollo, y no se publica ninguna.
