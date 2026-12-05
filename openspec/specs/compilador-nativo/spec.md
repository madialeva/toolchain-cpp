# compilador-nativo Specification

## Purpose

El GCC del sistema, el `gcc-toolset` de Enterprise Linux 9, que los componentes y los proyectos usan como compilador nativo por su ruta, en local y en el CI, y cuyos ejecutables solo necesitan la `libstdc++` del sistema.

## Requirements

### Requirement: GCC del sistema
El compilador nativo SHALL ser el GCC del sistema: el `gcc-toolset` de Enterprise Linux 9 de la versión mayor del fichero de versiones, instalado con los paquetes del sistema. El repositorio MUST NOT compilarlo. Los componentes que compilan con él MUST comprobar que está, y su versión mayor, antes de descargar nada, y lo usan por su ruta sin activarlo. MUST admitir C++26 con reflexión (`-freflection`), y lo compilado MUST arrancar con la `libstdc++` del sistema.

#### Scenario: Compilador del sistema
- **WHEN** el `gcc-toolset` de la versión mayor del fichero de versiones está instalado
- **THEN** su `g++` informa de esa versión mayor y compila un programa en C++26 que usa la reflexión, que se ejecuta desde una shell sin `LD_LIBRARY_PATH` y no tiene run path

#### Scenario: Sin el toolset
- **WHEN** se instala un componente que compila con el compilador nativo en una máquina sin ese `gcc-toolset`, o con el de otra versión mayor
- **THEN** falla antes de descargar nada y nombra el paquete del sistema que hay que instalar

#### Scenario: Sin activar el toolset
- **WHEN** se instala un componente nativo desde una shell que no ha activado el `gcc-toolset`, con el compilador y el enlazador del sistema primero en el PATH
- **THEN** compila y enlaza con el GCC y las binutils del toolset

#### Scenario: Ejecutables instalados
- **WHEN** se instalan los componentes nativos que llevan ejecutables, como `protoc` o las herramientas del Qt estático
- **THEN** ninguno tiene run path a una `libstdc++`, y todos arrancan con la del sistema
