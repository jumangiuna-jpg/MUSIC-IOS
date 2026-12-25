# Music iOS

Proyecto inicial de reproductor para iPad con iOS 9.3.5 y arquitectura ARMv7 (32 bits).

## Estado
Esta es una base inicial compilable en un entorno Apple antiguo compatible; todavía no es un reproductor completo.
Incluye una interfaz inicial, reproducción de archivos de audio locales mediante AVPlayer y controles básicos.
La búsqueda y reproducción desde YouTube Music quedan pendientes: no existe una API pública estable que garantice
compatibilidad con iOS 9. No se incluyen descargas de contenido protegido.

## Requisito de compilación
Para generar un IPA ARMv7/iOS 9 se necesita un Mac con una versión antigua de Xcode/iOS SDK que aún incluya
el soporte ARMv7. Los runners actuales de GitHub Actions y las versiones recientes de Xcode no son adecuados
para compilar aplicaciones de 32 bits. El proyecto no puede generar un IPA funcional desde Termux por sí solo.

## Abrir
Abre `Music-iOS.xcodeproj` en una versión compatible de Xcode. Configura el equipo de firma si corresponde.
Para instalación en un dispositivo con jailbreak, el empaquetado e instalación deben realizarse respetando
la firma y los requisitos de iOS.

## Próximos pasos
1. Confirmar el modelo exacto del iPad desde Ajustes > General > Información.
2. Compilar primero una versión mínima en ARMv7.
3. Probar reproducción local y controles en el dispositivo.
4. Añadir biblioteca, listas, carátulas y una fuente de streaming legal y técnicamente compatible.
