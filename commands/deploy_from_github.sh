#!/usr/bin/env bash
set -euo pipefail

project=${1:?Pass the deployment checkout directory}
cd "$project"
mkdir -p .deploy-status

release_ref=refs/remotes/origin/deploy/ec2
if ! git ls-remote --exit-code origin refs/heads/deploy/ec2 >/dev/null; then
    exit 0
fi
git fetch --no-tags origin "refs/heads/deploy/ec2:$release_ref"
revision=$(git rev-parse "$release_ref")

if [[ -f .deploy-status/revision && $(<.deploy-status/revision) == "$revision" ]]; then
    exit 0
fi

git switch --detach "$revision"
sudo -n docker compose --project-name mate-fastapi-homework-5 --parallel 1 \
    -f docker-compose-prod.yml up -d --build

for attempt in {1..60}; do
    if curl --fail --silent --max-time 5 \
        'http://127.0.0.1/api/v1/theater/movies/?per_page=1' >/dev/null; then
        printf '%s\n' "$revision" > .deploy-status/revision.tmp
        chmod 0644 .deploy-status/revision.tmp
        mv .deploy-status/revision.tmp .deploy-status/revision
        exit 0
    fi
    sleep 5
done

printf 'The movie API did not become ready for %s\n' "$revision" >&2
exit 1
