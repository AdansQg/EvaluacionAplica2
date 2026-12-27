# Guía manual de ejecución y evidencias

## Requisitos

Docker Desktop operativo (incluido Kubernetes si se demostrará P09), Terraform >= 1.6, Python 3.12, PowerShell, Git y, para automatización, un runner/agent propio con esas herramientas. No se requieren credenciales personales: el emulador usa datos ficticios `test/test` definidos solo en Terraform.

## Secuencia local

Ejecutar desde la raíz del repositorio, en este orden:

1. `git status` y `git rev-parse --short HEAD`
2. `docker compose config`
3. `docker compose up -d floci`
4. `terraform -chdir=terraform init -input=false`
5. `terraform -chdir=terraform fmt -check -recursive`
6. `terraform -chdir=terraform validate`
7. `terraform -chdir=terraform plan -out=ea2.tfplan -input=false`
8. `terraform -chdir=terraform apply ea2.tfplan`
9. `./scripts/package_lambda.ps1`
10. `$env:API_BASE_URL = terraform -chdir=terraform output -raw api_base_url_compose`
11. `docker compose build frontend`
12. `docker compose up -d frontend`
13. `docker compose ps`
14. `python -m unittest discover -s tests -v`
15. `$api = terraform -chdir=terraform output -raw api_base_url_host`
16. `./scripts/smoke.ps1 -ApiBaseUrl $api`
17. Abrir `http://localhost:8080`; crear y consultar el mismo préstamo ficticio.

El ZIP se genera en `lambda/lambda.zip`; `app.py` queda en su raíz. No incluirlo en el ZIP de entrega si se desea mantener la regla de artefactos generados fuera de fuentes; sí se puede mostrar como evidencia E06.

## Kubernetes (después de P01–P06)

1. `$apiId = terraform -chdir=terraform output -raw api_id`
2. Reemplazar `REEMPLAZAR_API_ID` en `k8s/configmap.yaml` por `$apiId`.
3. `kubectl apply -f k8s/namespace.yaml -f k8s/configmap.yaml -f k8s/deployment.yaml -f k8s/service.yaml`
4. `kubectl -n sise-equipos rollout status deployment/frontend`
5. `kubectl -n sise-equipos get pods,service`
6. Abrir `http://localhost:30080` y realizar alta/consulta.

La imagen debe existir en el Docker Desktop local con el tag `sise-equipos-frontend:local`; por eso Kubernetes usa `imagePullPolicy: IfNotPresent`.

## Automatización

GitHub Actions: registrar un runner **self-hosted** etiquetado `windows`, `ea2-lab` en la máquina de laboratorio. Debe ejecutar con el usuario que accede a Docker Desktop y tener Terraform/Python en PATH. El workflow bloquea ante cualquier fallo, archiva el ZIP y no usa secretos.

Jenkins: crear un agente con etiqueta `ea2-lab` y las mismas herramientas; crear Pipeline "from SCM" apuntando al repositorio y al `Jenkinsfile`. No configurar tokens en el Jenkinsfile. Guardar URL del build, número, SHA y artefacto.

## Evidencias requeridas

| Evidencia | Capturas/salidas reales a guardar |
|---|---|
| E01 | Diagrama de este informe, árbol de fuentes, SHA y `docker compose config`. |
| E02 | Dockerfile/.dockerignore, comando `docker compose build frontend`, etiqueta e imagen resultante. |
| E03 | `.tf`, salidas `init`, `fmt`, `validate` y resumen de `plan`. |
| E04 | `apply`, outputs y comprobación de tabla, Lambda y API/stage en FLOCI. |
| E05 | `docker compose ps`, URL `localhost:8080` y navegador creando/consultando el mismo ID. |
| E06 | Pruebas unitarias, listado/contenido del ZIP y matriz HTTP: health 200, alta 201, consulta 200, duplicado 409 sin sobrescritura, días inválidos 400 e inexistente 404. |
| E07 | YAML, URL de Actions, SHA, logs de cada etapa y artefacto ZIP. |
| E08 | Jenkinsfile, configuración SCM sin secretos, URL/número, SHA, logs y artefacto. |
| E09 | YAML, contexto Kubernetes, rollout, dos Pods Ready, Service y alta/consulta desde `localhost:30080`. |
| E10 | Política IAM, este análisis, salida del build fallido en rama de práctica y salida corregida con SHA. |

No sustituir estas pruebas con resultados esperados ni con capturas sin comando/etapa visible.
