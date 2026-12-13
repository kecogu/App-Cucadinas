# Cucadinas · Caja (iOS)

App para el iPhone con la caja, el stock y el resumen de mercados de Cucadinas.

- **Vender**: eliges el mercado, tocas el producto y el modelo, unidades, precio (editable para descuentos) y efectivo o tarjeta. Resta del stock al momento. Arriba, lo de hoy y lo de todo el mercado.
- **Stock**: lo que queda de cada producto y modelo, filtros (agotado, 1 o 2, con stock), «+1» al coser una, editar precios y modelos, productos nuevos. En el menú «⋯»: copia de seguridad, restaurar y exportar a Excel (CSV).
- **Resumen**: facturado por mercado desde 2024, detalle por día y lo más vendido, y la tabla de productos (más €, más uds, no salen).

Los datos se guardan en el propio iPhone. Viene cargada con el inventario y las ventas del Excel hasta Allande Mágico 2026.

## Cómo instalarla (gratis, desde Windows)

Cada vez que se sube un cambio a este repositorio, GitHub compila la app sola y la deja en **Releases** como `Cucadinas.ipa`.

1. En el PC instala **iTunes** e **iCloud** descargados de la web de Apple (no los de Microsoft Store) y **Sideloadly** (sideloadly.io).
2. Descarga el último `Cucadinas.ipa` de la sección **Releases** de este repositorio.
3. Conecta el iPhone por cable, abre Sideloadly, arrastra el `.ipa`, escribe tu Apple ID y pulsa **Start**.
4. En el iPhone: Ajustes → General → VPN y gestión de dispositivos → tu Apple ID → **Confiar**.
5. Desde iOS 16 hay que activar el **Modo de desarrollador** (Ajustes → Privacidad y seguridad) la primera vez.

Con un Apple ID gratuito la firma dura **7 días**: antes de que caduque, vuelve a abrir Sideloadly con el iPhone conectado y pulsa Start con el mismo `.ipa`. **Los datos no se pierden** al reinstalar mientras el identificador de la app sea el mismo.

Aun así, haz de vez en cuando una **copia de seguridad** (Stock → ⋯ → Guardar copia) y guárdala en Archivos o iCloud Drive.

## Si la compilación falla

En la pestaña **Actions**, abre la ejecución en rojo y pulsa **Re-run jobs**. Si el error es «The job was not acquired by Runner», no es un fallo de la app: GitHub no tenía un Mac libre en ese momento.
