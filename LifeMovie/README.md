# Life Movie para Windows

Life Movie es una aplicación de escritorio creada con Godot. Esta carpeta contiene el proyecto y sus scripts de captura; no incluye grabaciones ni cachés del equipo de desarrollo.

## Requisitos

- Windows 10/11 de 64 bits.
- El paquete portable publicado incluye Godot 4.7.2 y Python 3.14.10.
- FFmpeg disponible en `PATH` o como `ffmpeg.exe` junto al proyecto.

FFmpeg se distribuye por separado. Instálalo desde [ffmpeg.org](https://ffmpeg.org/download.html) y verifica que `ffmpeg -version` funcione en una terminal. Algunas compilaciones de FFmpeg incluyen componentes GPL; revisa la licencia de la compilación que instales.

## Ejecutar el paquete portable

1. Descarga y extrae `LifeMovie-Windows-Portable.zip`.
2. Instala FFmpeg y asegúrate de que `ffmpeg -version` funcione en una terminal, o coloca `ffmpeg.exe` en la carpeta `LifeMovie`.
3. Ejecuta `Iniciar_Life_Movie.bat`.

## Ejecutar desde el código fuente

1. Instala los requisitos.
2. Abre `project.godot` con Godot 4.7.2.
3. Ejecuta el proyecto con **F6/F5** desde el editor.

La app guarda sus preferencias en el espacio de usuario de Godot y usa la carpeta **Videos** de Windows como destino inicial. La captura depende de que Windows detecte la cámara y el micrófono.

## Publicación

Los archivos de ejecución y las instrucciones de descarga están en la página de versiones de GitHub. Este proyecto usa cámara, micrófono y FFmpeg local; no es una aplicación web ni graba desde GitHub Pages.
