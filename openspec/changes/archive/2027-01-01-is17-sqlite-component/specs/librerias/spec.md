# Spec Delta

## ADDED Requirements

### Requirement: SQLite
El componente de SQLite SHALL compilar con el compilador nativo, desde el tarball oficial, la versión de SQLite del fichero de versiones: la librería, estática y PIC, y la orden `sqlite3`. El resultado MUST NOT depender de las librerías opcionales que haya en el sistema, como zlib o readline. La librería compartida MUST NOT quedar instalada.

#### Scenario: Instalación
- **WHEN** se instala el componente
- **THEN** su prefijo tiene `libsqlite3.a`, sus cabeceras y `sqlite3`, que informa de la versión del fichero de versiones y solo necesita las bibliotecas de C del sistema

#### Scenario: Tarball alterado
- **WHEN** el tarball descargado no coincide con la suma que publica sqlite.org
- **THEN** la instalación falla antes de compilar y nombra el fichero

#### Scenario: Un proyecto con la del sistema instalada
- **WHEN** un proyecto con el prefijo del componente en `CMAKE_PREFIX_PATH` busca SQLite con CMake, y el sistema tiene también la suya
- **THEN** encuentra la del componente
