# Spec Delta

## MODIFIED Requirements

### Requirement: Compilador cruzado para Windows
El componente del compilador cruzado SHALL compilar e instalar un compilador de C y C++ que se ejecuta en Linux y genera ejecutables de Windows de 64 bits (x86_64). Lo compila con el compilador nativo del sistema, desde las fuentes oficiales de GCC, binutils y mingw-w64, en las versiones y con las opciones fijadas en el repositorio. MUST ser una release de GCC de la misma versión mayor que el nativo, y lo que instala MUST NOT depender de otro prefijo.

#### Scenario: Primera instalación
- **WHEN** se instala el componente con el compilador nativo del sistema instalado
- **THEN** el compilador cruzado queda en su prefijo e informa de la versión de GCC del fichero de versiones, de la misma versión mayor que el nativo

#### Scenario: Sin dependencias de otros prefijos
- **WHEN** se listan los run paths de los programas y las librerías compartidas del prefijo del compilador cruzado
- **THEN** ninguno apunta fuera del prefijo

#### Scenario: Directorio movido
- **WHEN** se mueve el prefijo del compilador cruzado a otra ruta
- **THEN** sigue encontrando sus cabeceras, sus librerías y sus herramientas en la ruta nueva
