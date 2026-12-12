#!/usr/bin/env bash
# Gives the Cloud Functions an account of their own, with only what they use
# (#5), in place of the default compute account, which is an Editor of the
# whole project. Run it once per project, signed in to gcloud as the
# projects' owner, before the code that names the account
# (functions/src/index.ts, setGlobalOptions' serviceAccount) reaches that
# project, dev first:
#
#   tools/setup_functions_service_account.sh dev
#   tools/setup_functions_service_account.sh prod
#
# Running it again changes nothing. What the functions use, read from
# functions/src (2026-11-29):
#   Firestore, through the Admin SDK            roles/datastore.user
#   Auth: accounts, claims, sign-out everywhere,
#     the setup and password reset links         roles/firebaseauth.admin
#   FCM, for pushes                              roles/firebasecloudmessaging.admin
#   Storage: team files, logos, chat photos and
#     backgrounds, in the project's own bucket   roles/storage.objectAdmin on that bucket
#   The Resend key, the server's Google key
#     for address lookups (#165) and the team
#     backups' settings (#162), and only them     roles/secretmanager.secretAccessor on RESEND_API_KEY,
#                                                  GEOCODING_API_KEY and BACKUPS
#   Google's count of the day's place searches,
#     for the Dashboard (#166)                   roles/monitoring.viewer
#   Remote Config, to read and publish the
#     minimum app versions (#193)                roles/cloudconfig.admin
#   Firestore and Storage triggers (Eventarc)    roles/eventarc.eventReceiver
#   The triggers and the schedules calling its
#     functions, as this account                 roles/run.invoker
#   Its own logs and metrics                     roles/logging.logWriter, roles/monitoring.metricWriter
# Nothing signs URLs or makes custom tokens, so it needs no token creator.
# The deploy account (tools/setup_github_deploys.sh) may act as it, to
# deploy functions that run as it.
set -euo pipefail
cd "$(dirname "$0")/.."

case "${1:-}" in
  dev) PROJECT=battleplan-dev-ecce4 ;;
  prod) PROJECT=battleplan-prod ;;
  *)
    echo "Usage: $0 dev|prod" >&2
    exit 64
    ;;
esac
NAME=functions-runtime
SA="$NAME@$PROJECT.iam.gserviceaccount.com"
BUCKET="gs://$PROJECT.firebasestorage.app"
DEPLOYER="github-deployer@$PROJECT.iam.gserviceaccount.com"

if ! gcloud iam service-accounts describe "$SA" --project "$PROJECT" >/dev/null 2>&1; then
  gcloud iam service-accounts create "$NAME" --project "$PROJECT" \
    --display-name="Cloud Functions" \
    --description="What BattlePlan's functions run as (#5)"
  # A new account takes a few seconds to be grantable.
  sleep 20
fi

for role in roles/datastore.user roles/firebaseauth.admin roles/firebasecloudmessaging.admin \
  roles/eventarc.eventReceiver roles/run.invoker roles/logging.logWriter roles/monitoring.metricWriter \
  roles/monitoring.viewer roles/cloudconfig.admin; do
  gcloud projects add-iam-policy-binding "$PROJECT" \
    --member="serviceAccount:$SA" --role="$role" --condition=None >/dev/null
  echo "Granted $role"
done
gcloud storage buckets add-iam-policy-binding "$BUCKET" \
  --member="serviceAccount:$SA" --role=roles/storage.objectAdmin >/dev/null
echo "Granted roles/storage.objectAdmin on $BUCKET"
gcloud secrets add-iam-policy-binding RESEND_API_KEY --project "$PROJECT" \
  --member="serviceAccount:$SA" --role=roles/secretmanager.secretAccessor >/dev/null
echo "Granted roles/secretmanager.secretAccessor on RESEND_API_KEY"
# The server's Google key (#165), made by hand in each project (TODO.md,
# "Where keys and secrets go"), and the backups' settings (#162), which
# tools/setup_backups.sh makes once there's a bucket (and grants this
# account itself when it runs after this script).
for secret in GEOCODING_API_KEY BACKUPS; do
  if gcloud secrets describe "$secret" --project "$PROJECT" >/dev/null 2>&1; then
    gcloud secrets add-iam-policy-binding "$secret" --project "$PROJECT" \
      --member="serviceAccount:$SA" --role=roles/secretmanager.secretAccessor >/dev/null
    echo "Granted roles/secretmanager.secretAccessor on $secret"
  fi
done
if gcloud iam service-accounts describe "$DEPLOYER" --project "$PROJECT" >/dev/null 2>&1; then
  gcloud iam service-accounts add-iam-policy-binding "$SA" --project "$PROJECT" \
    --member="serviceAccount:$DEPLOYER" --role=roles/iam.serviceAccountUser >/dev/null
  echo "Granted $DEPLOYER roles/iam.serviceAccountUser on $SA"
fi
echo "$PROJECT's functions can run as $SA once the code names it."
