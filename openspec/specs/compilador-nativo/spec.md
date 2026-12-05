# compilador-nativo Specification

## Purpose

El GCC nativo de los proyectos y de los componentes: el GCC del `gcc-toolset` de Enterprise Linux 9, compilado en el repositorio desde el paquete de fuentes del toolset, con el propio toolset, para el nivel base de x86-64. En el CI de los proyectos, esa misma release del toolset hace de compilador nativo.

## Requirements

### Requirement: GCC nativo
El componente del compilador nativo SHALL compilar e instalar GCC desde el paquete de fuentes del `gcc-toolset` de Enterprise Linux 9, en la versión y la release del fichero de versiones. La firma del paquete MUST comprobarse antes de compilar o borrar nada, contra la clave fijada por su huella. Lo compila con el `gcc-toolset` del sistema de la versión mayor del fichero de versiones, que usa por su ruta sin activarlo. Si ese toolset no está, MUST fallar antes de descargar nada. Lleva C y C++, sin bootstrap, con las binutils del toolset fijadas para que un cambio posterior del PATH no le dé otras. El compilador MUST admitir C++26 y la reflexión (`-freflection`). Su nivel de CPU por defecto, y el de su runtime, MUST ser el nivel base de x86-64.

#### Scenario: Instalación
- **WHEN** se instala el componente con el `gcc-toolset` instalado
- **THEN** su `g++` informa de la versión del fichero de versiones, y compila un programa en C++26 que usa la reflexión, que se ejecuta con su runtime estático y con el compartido

#### Scenario: Nivel base de x86-64
- **WHEN** se compila sin `-march` un programa con el runtime estático (`-static-libstdc++ -static-libgcc`)
- **THEN** el ejecutable no lleva ninguna instrucción de x86-64-v2 posterior al nivel base: SSE3, SSSE3, SSE4.1, SSE4.2, POPCNT ni CMPXCHG16B

#### Scenario: Sin el toolset
- **WHEN** se instala el componente en una máquina sin el `gcc-toolset`, o con el de otra versión mayor
- **THEN** falla antes de descargar nada y nombra el paquete del sistema que hay que instalar

#### Scenario: Paquete de fuentes sin una firma válida
- **WHEN** el paquete de fuentes está alterado, o la clave descargada no es la de la huella fijada
- **THEN** la instalación falla antes de compilar nada, nombrando el fichero, sin dejar nada instalado

#### Scenario: GCC del toolset en el CI
- **WHEN** el prefijo del compilador nativo es un enlace a un GCC de la misma versión, como el del `gcc-toolset` en el CI de los proyectos
- **THEN** el componente lo da por instalado y no compila nada

#### Scenario: Enlace a un GCC de otra versión
- **WHEN** el prefijo del compilador nativo es un enlace a un GCC de otra versión
- **THEN** el componente falla sin borrar el enlace

#### Scenario: Ejecutables instalados
- **WHEN** se instalan los componentes nativos que llevan ejecutables, como `protoc` o las herramientas del Qt estático
- **THEN** arrancan sin `LD_LIBRARY_PATH`, con un run path a la `libstdc++` del compilador nativo
