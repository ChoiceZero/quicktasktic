<img src="assets/icon.svg" width="64" height="64" alt="">

# Quicktasktic

Tareas por grupos, como tarjetas. Android, Windows y Linux. 100% local: sin cuentas, sin Internet, sin telemetría.

- **Grupos → tareas.** Crea grupos (p. ej. «🎂 Cumpleaños») y añade tareas como tarjetas. Arrastra para ordenar.
- **Completadas abajo.** Al completar una tarea baja a la sección plegable «Completadas»; desde ahí puedes desarchivarla.
- **Prioridad y opcionales.** Marca una tarea como baja, media o alta (etiqueta en la esquina de la tarjeta) o como opcional.
- **Filtros.** Por prioridad, opcionales o no, y con día, enlace o nota; en los grupos, la Agenda y la búsqueda.
- **Papelera.** Eliminar una tarea la manda a la «Papelera» del grupo; ahí se restaura o se borra para siempre, y se vacía sola pasado el tiempo que elijas en Configuración.
- **Posponer.** Desde el editor, manda una tarea a «Pospuestas» y elige cuándo vuelve a aparecer (o que no vuelva sola).
- **Arrastrar entre secciones.** Suelta una tarjeta en pendientes, «Pospuestas», «Completadas» o «Papelera».
- **Varias tareas a la vez.** Pega una lista o escribe con `Mayús+Intro`: cada línea es una tarea.
- **Configuración inicial y tutorial.** La primera vez eliges idioma, tema y enlaces; el tutorial está siempre en Configuración.
- **Tipos de tarjeta.** Pega un enlace, email o teléfono en la barra y la tarjeta toma su color e icono: YouTube (rojo), música (verde), código (violeta), mapas (naranja), documentos (ámbar), email (turquesa), teléfono (rosa), otros enlaces (azul) y notas (neutro).
- **Notas avanzadas.** Botones de día y enlace en la barra de añadir, lugar resaltado (se abre en el mapa) y enlaces resaltados en las notas.
- **Progreso.** Cada tarea tiene un porcentaje editable (0-100 %) con barra en la tarjeta.
- **Notas largas plegables.** Las notas de más de dos líneas se pliegan; «Ver más» las despliega.
- **Agenda.** Asigna un día a cualquier tarea y míralas todas ordenadas por día (con atrasadas).
- **Búsqueda.** `Ctrl+K` busca en títulos, enlaces y notas de todos los grupos.
- **Exportar e importar.** Copia de seguridad `.json` o lista de texto `.md`, de todo o de un grupo. Al importar eliges «Añadir» o «Reemplazar».
- **Idiomas.** Español e inglés; por defecto sigue el idioma del sistema.
- **Configuración.** Tema claro/oscuro/sistema, idioma, exportar/importar, borrar datos.
- **Acerca de.** Desarrollador, apoyo, privacidad, licencia y licencias de terceros.

## Capturas

<img src="docs/screenshots/escritorio-oscuro.png" width="600" alt="Escritorio, tema oscuro">
<img src="docs/screenshots/movil-completadas.png" width="200" alt="Móvil con completadas desplegadas">

<img src="docs/screenshots/escritorio-claro.png" width="400" alt="Tema claro"> <img src="docs/screenshots/busqueda.png" width="400" alt="Búsqueda">
<img src="docs/screenshots/agenda.png" width="400" alt="Agenda por días"> <img src="docs/screenshots/tipos-y-exportar.png" width="400" alt="Tipos de tarjeta y exportar grupo">
<img src="docs/screenshots/english.png" width="400" alt="Interfaz en inglés">
<img src="docs/screenshots/configuracion.png" width="400" alt="Configuración"> <img src="docs/screenshots/acerca-de.png" width="400" alt="Acerca de">

## Descargas

Ver [Releases](../../releases): APK firmados (arm64, armv7, x86_64, universal), `.zip` de Windows y `.tar.gz` de Linux (incluye `install.sh`).

Todos los workflows son manuales: *Actions → (workflow) → Run workflow*.

- **Release estable:** `.github/workflows/release.yml`; pide la etiqueta `vX.Y.Z` y la crea en el commit de la rama elegida.
- **Pre-release:** `.github/workflows/prerelease.yml`; publica `vX.Y.Z-pre.N`.
- **CI:** `.github/workflows/ci.yml`; analyze, tests y build de las 3 plataformas sin publicar.

## Desarrollo

```sh
flutter pub get
flutter test
flutter run -d linux   # o windows / un dispositivo Android
```

### Firma de Android

Local: `android/key.properties` (ignorado por git) con `storeFile`, `storePassword`, `keyAlias`, `keyPassword`.
Sin él, `--release` firma con la clave debug.

CI: secretos del repositorio `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.

## Privacidad

La app no pide permiso de Internet. Los datos viven en un único archivo JSON en el dispositivo
(`quicktasktic.json` en la carpeta de soporte de la app).

## Licencia

[MIT](LICENSE) © 2026 Unax Martinez Llorente
