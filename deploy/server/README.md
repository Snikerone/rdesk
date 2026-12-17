# Despliegue de Servidor Propio RDesk (`hbbs` + `hbbr`) — MiApp.cl

Por defecto, **RDesk** funciona con los servidores públicos de RustDesk sin necesidad de infraestructura adicional. Cuando decidas migrar a tu propio servidor (`rdesk.miapp.cl`) para máxima velocidad, privacidad y cero saturación, puedes usar **Google Cloud Platform (GCP)** o un **PC antiguo**.

---

## Opción 1: Google Cloud Platform (GCP Compute Engine) — Recomendada

> **Importante:** usa **Compute Engine (VM Linux)**, no Cloud Run ni App Engine, porque `hbbs`/`hbbr` requieren puertos TCP y UDP directos (`21115–21117/tcp` y `21116/udp`).

- **Plan gratuito (GCP Always Free):** VM `e2-micro` en `us-east1`, `us-central1` o `us-west1` (2 vCPU compartidas, 1 GB RAM, 30 GB disco estándar). Costo base \$0/mes; solo vigila el tráfico saliente gratuito (1 GB/mes en EE.UU.; en modo P2P casi no consume tráfico).
- **Baja latencia desde Chile:** VM `e2-micro` en `southamerica-west1` (Santiago), aprox. \$8–\$10 USD/mes.

### Pasos rápidos en GCP
1. Crear regla de firewall:
   ```bash
   gcloud compute firewall-rules create allow-rdesk-server \
     --allow=tcp:21115-21117,udp:21116 \
     --target-tags=rdesk-server
   ```
2. Crear VM Ubuntu/Debian (`e2-micro`) con etiqueta `rdesk-server` y reservar su IP externa estática.
3. Apuntar el registro DNS `A` `rdesk.miapp.cl` a esa IP externa.
4. En la VM, instalar Docker y levantar el stack:
   ```bash
   docker compose up -d
   cat ./data/id_ed25519.pub
   ```

---

## Opción 2: PC Antiguo en Casa u Oficina

Un PC antiguo (desde un Dual Core con 2 GB de RAM y Linux ligero como Ubuntu Server o Debian) **sobra en potencia** para correr `hbbs` y `hbbr`.

### Condiciones que debes verificar antes de usarlo
1. **Sin CGNAT en tu proveedor de internet (ISP):** en Chile, muchos planes residenciales usan CGNAT (IP compartida), lo que impide abrir puertos entrantes desde internet. Verifica que la IP WAN de tu router coincida con tu IP pública en `https://ifconfig.me`.
2. **Redirección de puertos (Port Forwarding) en el router** hacia la IP local fija del PC antiguo:
   - TCP `21115`, `21116`, `21117`
   - UDP `21116`
3. **DNS dinámico (DDNS)** si tu IP pública cambia (por ejemplo Cloudflare DDNS actualizando `rdesk.miapp.cl`).
4. **Energía 24/7:** el PC debe permanecer encendido para que los clientes puedan encontrarse.

> **Resumen:** si tu internet hogar tiene CGNAT o cortes de luz/router, **GCP Compute Engine `e2-micro`** es más estable y te ahorra mantener hardware encendido 24/7. Si tienes fibra con IP pública real (sin CGNAT), el PC antiguo con Linux + Docker funciona excelente a costo \$0.

---

## Conectar tu servidor a las compilaciones de RDesk (GitHub Actions)

Una vez que tengas `rdesk.miapp.cl` corriendo y tu clave pública (`./data/id_ed25519.pub`), agrega estos dos **Secrets** en tu repositorio de GitHub (`Settings > Secrets and variables > Actions`):

- `RDESK_RENDEZVOUS_SERVER`: `rdesk.miapp.cl`
- `RDESK_PUB_KEY`: *(contenido completo de `id_ed25519.pub`)*

Al volver a ejecutar el workflow **RDesk Multiplatform Release (MiApp.cl)**, todos los binarios (Windows, macOS, Linux y Android) quedarán preconfigurados automáticamente para usar tu servidor privado.
