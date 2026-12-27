#!/usr/bin/env bash
set -euo pipefail
exec 3>&1 >/dev/null 2>&1
dir=$(dirname "$0")
bin="$RUNNER_TEMP/bin"
echo "SMOKE_01" >&3
bash "$dir/check.sh" "$bin"
cd "$RUNNER_TEMP"
echo "SMOKE_02" >&3
sudo apt-get update -qq
sudo apt-get install -y skopeo
echo "SMOKE_03" >&3
docker buildx create --driver docker-container --use
echo "SMOKE_04" >&3
docker buildx build --no-cache --sbom=false --provenance=false \
  -f "$GITHUB_WORKSPACE/$dir/Runtime.Dockerfile" --output type=oci,dest=image.tar "$bin"
echo "SMOKE_05" >&3
skopeo copy oci-archive:image.tar docker-daemon:neweratv:test
test "$(docker image inspect --format '{{.Architecture}}:{{.Config.User}}' neweratv:test)" = "$ARCH:neweratv:neweratv"
echo "SMOKE_06" >&3
docker network create --internal smoke
trap 'docker rm -f app db || true; docker network rm smoke' EXIT
export POSTGRES_PASSWORD
POSTGRES_PASSWORD=$(openssl rand -hex 24)
echo "SMOKE_07" >&3
docker run -d --name db --network smoke -e POSTGRES_PASSWORD postgres:16-alpine
for i in {1..30}; do
  if docker exec db pg_isready -h 127.0.0.1 -U postgres; then break; fi
  sleep 1
done
docker exec db pg_isready -h 127.0.0.1 -U postgres
export DATABASE_URL="postgres://postgres:$POSTGRES_PASSWORD@db:5432/postgres"
export NEWERATV_PASSWORD
NEWERATV_PASSWORD=$(openssl rand -hex 24)
echo "SMOKE_08" >&3
docker run -d --name app --network smoke --cap-drop ALL --security-opt=no-new-privileges \
  -e NEWERATV_USERNAME=ci -e NEWERATV_PASSWORD -e DATABASE_URL neweratv:test
ip=$(docker inspect --format '{{.NetworkSettings.Networks.smoke.IPAddress}}' app)
echo "SMOKE_09" >&3
curl --retry 20 --retry-delay 1 --retry-connrefused -fsS --max-time 3 "http://$ip:8080/api/server-config" | jq -e --arg v "${TAG#v}" '.Version==$v'
echo "SMOKE_10" >&3
curl -fsS --max-time 5 "http://$ip:8080/login" -o login.html
grep -q '/assets/' login.html
