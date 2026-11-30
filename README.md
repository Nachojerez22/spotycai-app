# Spotycai para Android

<img src="assets/icon-512.png" width="96" align="right" alt="Logo de Spotycai">

App nativa (Flutter) de [play.spotycai.com](https://play.spotycai.com): las coplas del Carnaval de Cádiz.

## Diseño

Temática del Carnaval de Cádiz: fondo de noche de Carnaval, dorado de la cúpula de la Catedral, rojo
del Gran Teatro Falla y turquesa de La Caleta, con confeti y serpentinas. El logo es un antifaz con
un "play" en el ojo (`assets/images/generate_logo.py` genera los SVG; los iconos de Android salen de
ahí; el logo de dentro de la app es `logo_mark.png`). Títulos en Lilita One (licencia OFL). Cada modalidad tiene su color y el inicio muestra la
cuenta atrás para el domingo de Carnaval.

## Qué hace

- **Inicio:** Novedades, Discos destacados y Pistas destacadas (los mismos canales que la web).
- **Modalidades:** chirigotas, comparsas, coros, cuartetos... y dentro de cada una sus autores, discos y pistas.
- **Autores:** listado completo con su ficha (pistas populares, discos, autores similares).
- **Buscar:** autores, discos, listas y pistas.
- **Cuenta:** inicio de sesión y registro con la misma cuenta de la web (la sesión se recuerda).
- **Biblioteca:** Me gusta, listas propias (crear, borrar, añadir y quitar pistas), discos y autores guardados.
- **Reproductor:** cola (reproducir a continuación, añadir, quitar), aleatorio, repetir, temporizador para
  dormir, compartir y recuerda lo último que sonaba al volver a abrir la app.
- **Pantalla apagada:** servicio de audio en primer plano con controles en la notificación, la pantalla de
  bloqueo, auriculares y Bluetooth. Se pausa al desconectar los auriculares.
- **Android Auto:** navegación por Novedades, Destacados, Pistas destacadas, Modalidades, Me gusta y Mis
  listas, búsqueda y voz ("Ok Google, pon Los Pibes en Spotycai").

### Android Auto con el APK de GitHub

Android Auto solo muestra apps instaladas desde Google Play, salvo que se activen las fuentes
desconocidas: en el móvil, abre **Android Auto → Ajustes**, pulsa 10 veces sobre **Versión** para
activar el modo desarrollador, y en el menú ⋮ → **Ajustes de desarrollador** marca
**Fuentes desconocidas**.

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
| Inicio de sesión / registro | `POST /auth/login`, `POST /auth/register` (formulario de la web, con cookie CSRF) |
| Usuario y "me gusta" | `bootstrap-data` |
| Biblioteca | `users/me/liked-tracks`, `liked-albums`, `liked-artists`, `users/me/playlists` |
| Me gusta | `POST users/me/add-to-library` / `remove-from-library` |
| Listas | `playlists/{id}/tracks`, `POST playlists`, `POST playlists/{id}/tracks/add` / `remove` |

La app habla con el servidor igual que la web (Laravel Sanctum en modo "stateful"): todas las
peticiones llevan `Referer: https://play.spotycai.com/` y las cookies de sesión (guardadas en el
móvil con "recordarme"), y las que modifican algo llevan el token CSRF de la cookie `XSRF-TOKEN`
(se obtiene de `/sanctum/csrf-cookie`). No se usan tokens `Authorization: Bearer`: el servidor los
rechazaba (todas las peticiones con sesión daban 401). Si en el panel de BeMusic se cambia el dominio o se exige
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

## Firma del APK

El CI firma con la clave del repositorio si existen los secretos `ANDROID_KEYSTORE_BASE64` (el
`.jks` en base64) y `ANDROID_KEYSTORE_PASSWORD` (alias `spotycai`). Sin ellos firma con una clave
temporal distinta en cada compilación, y Android no deja instalar una versión encima de otra.

## Pendiente

- Verificación en dos pasos al iniciar sesión.
- Publicar en Google Play (cuenta de desarrollador).
