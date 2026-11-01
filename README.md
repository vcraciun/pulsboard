# PulseBoard

Proiect didactic pentru un curs DevOps: un API Flask și un worker HTTP verifică disponibilitatea unor URL-uri, iar rezultatele sunt păstrate în PostgreSQL. Nu sunt necesare date voluminoase, servicii externe sau GPU.

Componentele sunt aceeași imagine Docker non-root:

- **web** — Flask + Gunicorn, API pe portul `8000`;
- **worker** — Requests + PostgreSQL, verificări la 30 de secunde și metrici Prometheus pe `8001`;
- **db** — PostgreSQL 16, cu volum persistent în Compose;
- **monitoring** — Prometheus și Grafana, opționale prin profilul Compose `monitoring`.

## Cerințe

Pentru cea mai simplă rulare sunt suficiente Docker Engine și Docker Compose v2. Pentru testele locale sunt necesare Python 3.12 și dependențele din `requirements-dev.txt`.

## Pornire rapidă cu Docker Compose

```bash
cp .env.example .env
# Schimbă placeholder-ele din .env înainte de orice utilizare partajată.
docker compose up --build -d db web worker
./scripts/healthcheck.sh
```

Pe Windows, scripturile Bash pot fi rulate din Git Bash/WSL, sau verificările pot fi făcu direct cu `curl`.

Adaugă o țintă și consultă rezultatele:

```bash
curl -X POST http://localhost:8000/api/targets \
  -H 'Content-Type: application/json' \
  -d '{"name":"Example","url":"https://example.com"}'

curl http://localhost:8000/api/targets
curl 'http://localhost:8000/api/targets/1/checks?limit=10'
```

Workerul face o verificare imediat la pornire și apoi la intervalul configurat (`30` secunde implicit), cu timeout de `5` secunde. Un status HTTP între 200 și 399 este considerat succes; erorile de rețea și celelalte statusuri sunt salvate ca eșecuri.

Oprire:

```bash
docker compose --profile monitoring down
# Șterge și datele locale, numai dacă acest lucru este intenționat:
docker compose --profile monitoring down -v
```

## Demo opțional Docker Swarm

`stack.yaml` este destinat unui laborator Swarm cu imaginea deja construită sau publicată. Nu include directive `build` sau `depends_on`, care nu sunt folosite de Swarm.

```bash
docker build -t pulsboard:local .
docker swarm init
docker stack deploy -c stack.yaml pulsboard
docker stack services pulsboard
# Curățenie numai după încheierea demo-ului:
docker stack rm pulsboard
docker swarm leave --force
```

Pe un cluster cu mai multe noduri, folosește o imagine dintr-un registry accesibil tuturor nodurilor. Baza de date rămâne pe manager doar pentru simplificarea laboratorului.

## API și sonde

| Metodă | Cale | Rol |
|---|---|---|
| GET | `/health` | Liveness; nu interoghează baza de date |
| GET | `/ready` | Readiness; execută `SELECT 1` în PostgreSQL |
| GET | `/metrics` | Metrici Prometheus ale API-ului |
| GET | `/api/targets` | Lista țintelor |
| POST | `/api/targets` | Creează o țintă cu JSON `{"name":"...","url":"https://..."}` |
| GET | `/api/targets/<id>/checks` | Ultimele verificări; `limit` implicit 50, maximum 200 |

Metricile workerului sunt la `http://localhost:8001/metrics`. Sunt expuse, între altele, `pulsboard_http_requests_total`, `pulsboard_http_request_duration_seconds`, `pulsboard_worker_checks_total`, `pulsboard_worker_check_duration_seconds`, `pulsboard_worker_targets_checked` și `pulsboard_worker_target_up`.

## Demo S1 fără PostgreSQL

Pentru primul laborator Docker, aplicația poate porni izolat cu `PULSBOARD_INIT_DB=false`. În acest mod este verificat numai `/health`; `/ready` și API-ul necesită în continuare PostgreSQL. Valoarea implicită `true` rămâne neschimbată pentru Compose și deployment.

## Teste unitare fără PostgreSQL real

Testele folosesc clientul de test Flask și duble pentru funcțiile de acces la date; nu deschid conexiuni PostgreSQL sau HTTP externe.

```bash
python -m venv .venv
# Linux/macOS: source .venv/bin/activate
# Windows PowerShell: .venv\Scripts\Activate.ps1
python -m pip install -r requirements-dev.txt
python -m pytest -q
```

## Monitorizare locală

```bash
docker compose --profile monitoring up --build -d
```

- Prometheus: `http://localhost:9090`;
- Grafana: `http://localhost:3000`, utilizatorul și parola din `.env`.

Prometheus colectează `web:8000/metrics` și `worker:8001/metrics`. Datasource-ul și dashboardul **PulseBoard - privire de ansamblu** sunt provisionate automat din `monitoring/grafana/provisioning`. Regulile din `monitoring/alert_rules.yml` sunt vizibile în pagina Prometheus **Alerts**; notificările externe și Alertmanager nu sunt configurate în laborator.

## Kubernetes cu kind

Manifestele din `k8s/` includ namespace, ConfigMap, Secret placeholder, PostgreSQL, web, worker și Services. Baza folosește `emptyDir`, deci datele nu supraviețuiesc ștergerii podului; este o configurație de laborator.

```bash
docker build -t pulsboard:local .
kind create cluster --name pulsboard
kind load docker-image pulsboard:local --name pulsboard
kubectl apply -k k8s/
kubectl -n pulsboard rollout status deployment/postgres
kubectl -n pulsboard rollout status deployment/web
kubectl -n pulsboard port-forward service/web 8000:8000
```

Secretul inclus este intenționat vizibil și are doar rol de placeholder pentru kind. Nu trebuie refolosit într-un mediu real.

## Helm

Chartul nu are dependențe externe. Cu imaginea `pulsboard:local` încărcată în kind:

```bash
helm upgrade --install pulsboard ./helm/pulsboard \
  --namespace pulsboard --create-namespace \
  --values ./helm/pulsboard/values-dev.yaml
kubectl -n pulsboard port-forward service/pulsboard-pulsboard-web 8000:8000
```

`values-dev.yaml` folosește o replică web, un NodePort și parole placeholder. Pentru alte medii, schimbă imaginea, parola și politicile de acces; ideal, secretul trebuie furnizat printr-un manager dedicat, nu prin Git.

## Hetzner Cloud cu Terraform

`terraform/` declară un server Ubuntu 24.04, o cheie SSH existentă și un firewall pentru SSH/API. Nu rulează automat `apply`.

```bash
cd terraform
export TF_VAR_hcloud_token='tokenul-furnizat-la-rulare'
cp terraform.tfvars.example terraform.tfvars
# Editează cheia SSH și CIDR-urile; nu trimite terraform.tfvars în Git.
terraform init
terraform plan
terraform apply
```

Costurile și crearea resurselor apar numai după `apply`. Restricționează `allowed_ssh_cidrs` la IP-ul propriu. Tokenul trebuie transmis prin mediu sau printr-un secret manager, nu salvat în Git.

## Configurare și deploy cu Ansible

Exemplul este pentru Ubuntu 24.04 și instalează pachetele Ubuntu `docker.io`, `docker-compose-v2` și `ufw`. Copiază Compose/monitorizarea, scrie `.env` cu permisiuni restrictive și asigură serviciile pornite. Taskurile APT, Docker și UFW sunt idempotente.

```bash
cp ansible/inventory.ini.example ansible/inventory.ini
# Editează IP-ul și utilizatorul.
export POSTGRES_PASSWORD='o-parola-lunga-generata-local'
export GF_SECURITY_ADMIN_PASSWORD='alta-parola-lunga-generata-local'
export PULSBOARD_IMAGE='ghcr.io/organizatie/pulsboard'
export PULSBOARD_TAG='sha-COMMIT'
ansible-playbook -i ansible/inventory.ini ansible/playbook.yml
```

Pentru imagini GHCR private, autentifică mai întâi Docker pe server. Parola minimă cerută de playbook este de 16 caractere; valorile nu sunt afișate în logurile taskului care scrie `.env`.

## CI/CD, deploy și rollback

Workflow-ul `.github/workflows/ci-cd.yml` are trei etape:

1. teste unitare;
2. build Docker și scanare Trivy pentru vulnerabilități HIGH/CRITICAL remediate;
3. pe `main`, publicare în GHCR cu taguri `sha-<commit>` și `latest`, apoi deploy prin mediul protejat GitHub `production`.

Configurează environment-ul `production` cu aprobare, variabilele `DEPLOY_HOST`, `DEPLOY_USER`, `DEPLOY_PATH` și secretele `DEPLOY_SSH_PRIVATE_KEY` și `DEPLOY_KNOWN_HOSTS`. `DEPLOY_KNOWN_HOSTS` conține cheia publică a serverului, obținută printr-un canal verificat de administrator; nu o accepta oarbă la prima conexiune. Serverul trebuie să conțină `compose.yaml`, `.env` și configurația de monitorizare (de exemplu, instalate prin Ansible). Pipeline-ul nu include parole în URL-uri sau comenzi SSH.

Deploy manual, cu aceleași variabile de mediu:

```bash
export DEPLOY_HOST=server.example.com
export DEPLOY_USER=root
export DEPLOY_PATH=/opt/pulsboard
export PULSBOARD_IMAGE=ghcr.io/organizatie/pulsboard
export PULSBOARD_TAG=sha-COMMIT
./scripts/deploy.sh
```

Rollback la o imagine care există încă în registry:

```bash
export PULSBOARD_IMAGE=ghcr.io/organizatie/pulsboard
./scripts/rollback.sh sha-COMMIT_ANTERIOR
```

Healthcheck-ul poate fi sărit doar controlat, cu `RUN_HEALTHCHECK=false`, sau poate folosi alt URL prin `HEALTHCHECK_URL`.

## Limite intenționate și recomandări

- Proiectul nu configurează TLS, autentificare API sau limitarea ratelor; nu expune API-ul nemodificat pe Internet în producție.
- Workerul poate accesa URL-uri interne dacă sunt adăugate ca ținte (risc SSRF). Într-un mediu real sunt necesare validare de rețea, politici de egress și autentificare.
- Secreturile din `.env.example`, kind și Helm sunt exclusiv placeholdere. Compose și manifestele nu sunt un secret manager.
- PostgreSQL din kind/Helm nu are backup sau volum persistent; Compose are volum local, dar nu backup automat.
- Un singur worker evită verificări duplicate. Scalarea workerului ar necesita planificare distribuită sau blocări.
- Metricile nu sunt autentificate, iar porturile Prometheus/Grafana sunt publicate doar pentru laboratorul local.
