# Spotycai para Android

App nativa (Flutter) de [play.spotycai.com](https://play.spotycai.com): las coplas del Carnaval de Cádiz.

## Qué hace

- **Inicio:** Novedades, Discos destacados y Pistas destacadas (los mismos canales que la web).
- **Modalidades:** chirigotas, comparsas, coros, cuartetos... y dentro de cada una sus autores, discos y pistas.
- **Autores:** listado completo con su ficha (pistas populares, discos, autores similares).
- **Buscar:** autores, discos y pistas.
- **Reproductor:** cola, aleatorio, repetir, barra de progreso, mini reproductor y reproducción en
  segundo plano con controles en la notificación y la pantalla de bloqueo.

## Cómo está hecha la web (y cómo la usa la app)

La web es **BeMusic 3.1.5** (Laravel + React). La app usa la misma API JSON que la web
(`https://play.spotycai.com/api/v1/...`), así que el contenido que subas a la web aparece en la app
sin hacer nada más.

| Pantalla | Endpoint |
|---|---|
| Canal (Novedades, Autores, Modalidades...) | `channel/{slug}?returnContentOnly=true&page=N` |
| Una modalidad | `channel/genre?restriction={nombre}` |
| Disco | `albums/{id}` |
| Autor | `artists/{id}` y `artists/{id}/albums?page=N` |
| Búsqueda | `search?query=...` |

La API acepta invitados porque Laravel Sanctum trata como "de la propia web" las peticiones con
`Referer: https://play.spotycai.com/`. Si en el panel de BeMusic se cambia el dominio o se exige
iniciar sesión para escuchar, habrá que ajustar `lib/api/api.dart`.

Los MP3 y las carátulas se sirven directamente desde Backblaze B2.

## Desarrollo

```bash
flutter pub get
flutter analyze
flutter test
flutter run            # con un móvil Android conectado o un emulador
flutter build apk      # APK en build/app/outputs/flutter-apk/
```

**Descarga directa de la última versión:**
https://github.com/Nachojerez22/spotycai-app/releases/download/ultima/spotycai.apk

Cada push a `main` compila el APK en GitHub Actions y lo publica en esa release. Para instalarlo hay que permitir "instalar apps de origen desconocido".

## Pendiente

- Iniciar sesión, "me gusta" y listas de reproducción del usuario.
- Clave de firma propia para publicar en Google Play.
