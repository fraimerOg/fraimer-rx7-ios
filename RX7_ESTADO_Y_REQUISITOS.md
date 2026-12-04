# RX7 — Estado del proyecto y requisitos aprobados

## Versión 3.1
- Interfaz nativa SwiftUI, no WebView ni pantallas completas como imágenes.
- Fuente: native/RX7App.swift; recursos: native/PrepareArtwork.swift; compilación: .github/workflows/native-ipa.yml.
- Compilación 47417270065, commit c8ad541ff8fccbdb4e72d3db8d76ac69681b5665, artefacto RX7_Native 15883952789. El usuario indicó que le gustó la versión instalada, salvo el fondo.
- Bundle ID: app.fraimerrx7.licenses.
- Licencias mediante HTTPS POST a https://fbamendlqyhirwkabcjk.supabase.co/functions/v1/fraimer-licenses/v1/activate; conservar Keychain, vinculación por dispositivo y verificación periódica. No incluir claves privadas ni licencias reales en el repositorio.
- Controles exclusivamente visuales independientes, sin modificar ni interactuar con el juego.
- Ediciones, Funciones, Ajustes. Orden: AIM DRAG, AIM CUELLO, AIM CABEZA, AIM PECHO, BALAS MÁGICAS, ANTENA.
- Ajustes: estado y tiempo de licencia, verificación, cambio de clave, siete colores, iluminación, vista compacta, alto contraste y restablecimiento de controles. Enlaces de soporte pendientes de configurar.

## RX7 3.2 — requisitos aprobados, aún no implementados
- Conservar la distribución nativa de 3.1.
- Sustituir franjas verticales por fuego morado natural, envolvente y difuminado sobre negro profundo, en todos los apartados. Mantener logo navideño RX7, estética neón y referencias aprobadas.
- Panel web administrativo protegido y configuración visual remota mediante Supabase, separada del sistema de licencias.
- Permitir edición remota de fondos, logos, recursos gráficos, colores, brillo, textos, tipografías preinstaladas, iconos, orden de controles existentes y enlaces de soporte.
- Mantener configuración local válida si falla la red; no descargar ni ejecutar código remoto. Nuevas funciones nativas requieren IPA nuevo.
- Aviso premium solo tras aplicar correctamente una revisión visual nueva: RX7 UPDATE SYSTEM, ACTUALIZACIÓN COMPLETADA, versión/revisión, sincronización exitosa, estado real de licencia, novedades reales y botón DISFRUTAR LA ACTUALIZACIÓN.
- Conservar preferencias de apariencia y clave del usuario; validar recursos y proteger escrituras administrativas.
- Pruebas pendientes: compilación 3.2, integridad del IPA, sincronización real, prueba en iPhone, persistencia y comparación visual.
- Referencias del diseño: Interfaz neon RX7: campo de batalla.png; Interfaz neón de funciones gaming.png; RX7 navideño con brillo violeta.png; mockup de Ajustes con opciones del video. La vista web original está guardada en preview/web/part*.txt, no utilizarla como interfaz final.
