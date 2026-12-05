# Spec Delta

## MODIFIED Requirements

### Requirement: Uso desde un proyecto
El repositorio SHALL documentar cómo un proyecto clonado a su lado (`../toolchain-cpp`) usa los componentes instalados y el compilador nativo del sistema:
- desde sus presets de CMake, sin variables de entorno;
- desde sus scripts;
- desde su CI, con la versión de este repositorio que fija el proyecto, en el mismo sistema y con el mismo compilador nativo que en local.

Las rutas que documenta MUST ser las de la estructura del directorio de instalación, y la del compilador nativo del sistema.

#### Scenario: Un proyecto junto al repositorio
- **WHEN** un proyecto clonado junto a este repositorio configura un preset que nombra el compilador nativo del sistema por su ruta y los componentes instalados con una ruta relativa al proyecto
- **THEN** encuentra el compilador, Qt y las librerías, y compila
