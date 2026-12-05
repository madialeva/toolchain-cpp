# Spec Delta

## MODIFIED Requirements

### Requirement: CI del repositorio
Cada push a una rama `develop/**` o `release/**`, y cada pull request hacia una de ellas, SHALL ejecutar el CI del repositorio en GitHub Actions. El CI MUST:
- comprobar que la versión del repositorio coincide con la de la rama;
- comprobar todos los scripts con la comprobación de los scripts del repositorio: su sintaxis y shellcheck;
- instalar desde cero componentes rápidos en Oracle Linux 9, con el compilador nativo de local.

MUST NOT compilar GCC ni Qt.

#### Scenario: Versión que no coincide
- **WHEN** se hace push a `develop/v0.3.0` con la versión `0.2.0` en el repositorio
- **THEN** el CI falla e indica las dos versiones

#### Scenario: Error de sintaxis
- **WHEN** un script tiene un error de sintaxis de bash
- **THEN** el CI falla y nombra el script

#### Scenario: Aviso de shellcheck
- **WHEN** un script tiene algo que shellcheck señala, como una variable sin comillas que puede partirse en palabras
- **THEN** el CI falla y anota el aviso en el fichero y la línea del script

#### Scenario: Instalación de prueba
- **WHEN** el CI se ejecuta sobre un cambio correcto
- **THEN** instala en el contenedor de Oracle Linux 9 los paquetes del sistema, entre ellos el `gcc-toolset` del compilador nativo, instala con él los componentes de prueba y termina sin errores
