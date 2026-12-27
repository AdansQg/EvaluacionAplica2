# Informe técnico — EA2 SISE Equipos

## Arquitectura y decisiones

```mermaid
flowchart LR
  N[Navegador] --> F[Frontend + proxy :8080]
  F -->|/api/*| A[API Gateway emulado /dev]
  A --> L[Lambda Python 3.12 app.handler]
  L --> D[(DynamoDB ea2-prestamos)]
  C[Docker Compose] --> F
  C --> O[FLOCI :4566]
  O --> A
  O --> L
  O --> D
```

El frontend no conoce la URL pública desde el navegador: usa `/api/*` y el proxy recibe `API_BASE_URL`. En Compose se resuelve mediante el nombre de servicio `floci`; en Kubernetes se usa `host.docker.internal:14566`, que es la ruta del clúster Docker Desktop hacia FLOCI del host. La Lambda y las pruebas entregadas se preservaron porque ya validan el contrato: `id`, `equipo`, `responsable`, `dias` de 1 a 7, conflicto 409 y consulta 404.

## Seguridad

- No se versionan `.env`, estados/planes de Terraform, ZIP generado, cachés ni credenciales.
- Las claves `test/test` del proveedor solo sirven para el emulador local y no son secretos de AWS.
- La política Lambda limita DynamoDB a `GetItem` y `PutItem` sobre la tabla del caso; logs se justifican por separado.
- El contenedor se ejecuta como usuario sin privilegios y el Pod elimina capacidades Linux y usa filesystem raíz de solo lectura.
- En producción se debe añadir autenticación/autorización, HTTPS, cifrado, auditoría, límites de API y una política de logs más específica. FLOCI no prueba la seguridad real de AWS.

## Fallo y recuperación (P10)

En una rama de práctica, cambiar temporalmente una aserción de `tests/test_app.py` para que falle. Ejecutar el pipeline: la etapa **Tests** debe detener las siguientes etapas. Guardar la salida fallida, restaurar la aserción original, confirmar el cambio y ejecutar nuevamente. No ocultar fallos con `|| true` ni modificar logs. Para recuperación operativa: revisar `docker compose ps`, logs de FLOCI/frontend, volver a aplicar Terraform si faltan recursos, recuperar `API_BASE_URL` desde outputs y reiniciar solo el frontend. No borrar el volumen `ea2-floci-data` antes de la revisión.

## Trazabilidad a completar tras ejecución

| Campo | Valor real a registrar |
|---|---|
| SHA de Git | `git rev-parse --short HEAD` |
| Ejecución Actions | URL de ejecución y SHA |
| Ejecución Jenkins | URL/número y SHA |
| Imagen | `sise-equipos-frontend:<SHA o BUILD_NUMBER>` |
| Artefacto | `lambda/lambda.zip` con huella del build |

Los resultados, enlaces y capturas se completan únicamente tras las ejecuciones reales.
