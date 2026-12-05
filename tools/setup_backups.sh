#!/usr/bin/env bash
# Connects a project's team backups (SPEC ADMIN-11, ARCH §6.12, #162) to an
# S3-compatible bucket: Amazon S3 (recommended), Wasabi, or any other with
# an S3 API. Run it once per project, signed in to gcloud as the projects'
# owner, after making the bucket and an access key that can use only it:
#
#   tools/setup_backups.sh dev
#   tools/setup_backups.sh prod
#
# It asks for the provider, region, bucket, and access key (the secret key
# is typed without showing), checks the key can write to and delete from
# the bucket, and saves it all as JSON in the project's Secret Manager
# secret BACKUPS, with the AES-256 key every backup is encrypted with. The
# functions read that secret when they run; there's nothing to deploy.
#
# The encryption key is made once and then kept: running this again (to
# change the bucket or the access key) keeps the project's key, and a
# project without one takes the other project's, so either can restore the
# other's backups (a team from prod into dev, or back). Without that key no
# backup can be read, by anyone, so keep a copy in 1Password: the end of
# the run says how to show it. Nothing secret is written to disk or put on
# a command line.
set -euo pipefail
cd "$(dirname "$0")/.."

case "${1:-}" in
  dev) PROJECT=battleplan-dev-ecce4 OTHER=battleplan-prod ;;
  prod) PROJECT=battleplan-prod OTHER=battleplan-dev-ecce4 ;;
  *)
    echo "Usage: $0 dev|prod" >&2
    exit 64
    ;;
esac
SECRET=BACKUPS
for tool in gcloud curl openssl python3; do
  command -v "$tool" >/dev/null || { echo "This needs $tool." >&2; exit 69; }
done

# A field of a project's BACKUPS JSON, or nothing if it has none.
field() {
  gcloud secrets versions access latest --secret="$SECRET" --project "$1" 2>/dev/null |
    python3 -c 'import json, sys
try: print(json.load(sys.stdin).get(sys.argv[1], ""))
except Exception: pass' "$2" || true
}

echo "Team backups for $PROJECT"
read -r -p "Provider, S3 or Wasabi [S3]: " PROVIDER
PROVIDER=${PROVIDER:-S3}
read -r -p "Region [us-east-1]: " REGION
REGION=${REGION:-us-east-1}
case "$(echo "$PROVIDER" | tr '[:upper:]' '[:lower:]')" in
  s3 | aws | "amazon s3")
    PROVIDER="Amazon S3"
    ENDPOINT="https://s3.$REGION.amazonaws.com"
    ;;
  wasabi)
    PROVIDER="Wasabi"
    ENDPOINT="https://s3.$REGION.wasabisys.com"
    ;;
  *)
    read -r -p "Endpoint (https://...): " ENDPOINT
    ;;
esac
read -r -p "Bucket name (lowercase letters, digits, dashes): " BUCKET
if ! [[ "$BUCKET" =~ ^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$ ]]; then
  echo "Use only lowercase letters, digits, and dashes, 3 to 63 of them (no dots)." >&2
  exit 65
fi
read -r -p "Access key ID: " KEY_ID
read -r -s -p "Secret access key (not shown): " SECRET_KEY
echo

# The key: this project's, else the other's, else a new one.
ENCRYPTION_KEY=$(field "$PROJECT" encryptionKey)
FROM="kept"
if [ -z "$ENCRYPTION_KEY" ]; then
  ENCRYPTION_KEY=$(field "$OTHER" encryptionKey)
  FROM="copied from $OTHER"
fi
if [ -z "$ENCRYPTION_KEY" ]; then
  ENCRYPTION_KEY=$(openssl rand -base64 32)
  FROM="new"
fi

# Checks the key can write and delete in the bucket, as the backups do.
# The key goes to curl on its standard input, never its command line.
echo "Checking the bucket..."
HOST=${ENDPOINT#https://}
case "$ENDPOINT" in
  *amazonaws.com) URL="https://$BUCKET.$HOST/setup-check.txt" ;;
  *) URL="$ENDPOINT/$BUCKET/setup-check.txt" ;;
esac
s3() {
  printf 'user = "%s:%s"\n' "$KEY_ID" "$SECRET_KEY" |
    curl --silent --show-error --fail --config - \
      --aws-sigv4 "aws:amz:$REGION:s3" "$@"
}
if ! s3 -X PUT --data-binary "BattlePlan backups check" -H "Content-Type: text/plain" "$URL" >/dev/null; then
  echo "The key couldn't write to $BUCKET at $ENDPOINT. Check the bucket name, region, and the key's permissions." >&2
  exit 1
fi
s3 -X DELETE "$URL" >/dev/null ||
  echo "Note: the key can write but couldn't delete. Backups older than 7 days can't be removed until it can." >&2
echo "The bucket works."

# The secret's JSON, from the shell's variables, straight to gcloud.
json() {
  PROVIDER="$PROVIDER" ENDPOINT="$ENDPOINT" REGION="$REGION" BUCKET="$BUCKET" \
    KEY_ID="$KEY_ID" SECRET_KEY="$SECRET_KEY" ENCRYPTION_KEY="$ENCRYPTION_KEY" \
    python3 -c 'import json, os
print(json.dumps({
  "provider": os.environ["PROVIDER"],
  "endpoint": os.environ["ENDPOINT"],
  "region": os.environ["REGION"],
  "bucket": os.environ["BUCKET"],
  "accessKeyId": os.environ["KEY_ID"],
  "secretAccessKey": os.environ["SECRET_KEY"],
  "encryptionKey": os.environ["ENCRYPTION_KEY"],
}))'
}
if gcloud secrets describe "$SECRET" --project "$PROJECT" >/dev/null 2>&1; then
  json | gcloud secrets versions add "$SECRET" --project "$PROJECT" --data-file=- >/dev/null
else
  json | gcloud secrets create "$SECRET" --project "$PROJECT" --replication-policy=automatic --data-file=- >/dev/null
fi
echo "Saved the $SECRET secret in $PROJECT (encryption key $FROM)."

# The functions may read it: as the default compute account, or as their
# own account once tools/setup_functions_service_account.sh made it.
NUMBER=$(gcloud projects describe "$PROJECT" --format='value(projectNumber)')
for SA in "$NUMBER-compute@developer.gserviceaccount.com" "functions-runtime@$PROJECT.iam.gserviceaccount.com"; do
  if gcloud iam service-accounts describe "$SA" --project "$PROJECT" >/dev/null 2>&1; then
    gcloud secrets add-iam-policy-binding "$SECRET" --project "$PROJECT" \
      --member="serviceAccount:$SA" --role=roles/secretmanager.secretAccessor >/dev/null
    echo "Granted $SA roles/secretmanager.secretAccessor on $SECRET"
  fi
done

echo
echo "Done. Within a few minutes the Super Admin Panel's Backups page shows the bucket,"
echo "and every team is backed up each night at 2 AM Central."
if [ "$FROM" = "new" ]; then
  echo
  echo "Save the encryption key in 1Password: no backup can be read without it."
  echo "It's the encryptionKey under the latest version's View secret value at"
  echo "  https://console.cloud.google.com/security/secret-manager/secret/$SECRET/versions?project=$PROJECT"
fi
