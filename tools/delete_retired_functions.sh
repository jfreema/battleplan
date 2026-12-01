#!/usr/bin/env bash
# Deletes, by name, the Cloud Functions that the code no longer has, before a
# deploy (#54). A deploy that can't ask, as CI's deploy to dev and the
# releases can't, won't delete a function that was taken out of
# functions/src: it stops, and the deploy fails. So the commit that takes a
# function out adds its name to RETIRED below, and those deploys run this
# first. A name the project no longer has is skipped, so a name can stay
# until dev and prod have both been released past it.
#
# An app that still calls a deleted function gets an error from then on, so
# only take out what no app in use calls: what the apps call goes on as a
# wrapper until Remote Config's min_supported_version is past the last app
# version that calls it (the old invite callables, TODO.md).
#
#   tools/delete_retired_functions.sh <project>
#
# Never put a name here that the code still exports, or a codebase's name.
set -uo pipefail
project=${1:?usage: tools/delete_retired_functions.sh <project>}
FIREBASE=${FIREBASE:-npx --yes firebase-tools@15}

RETIRED=(
  # #54 (2026-11-29): the Super Admin Panel's callables, now ops of `admin`.
  adminArchiveGroup adminCreateUser adminDashboard adminDeleteGroup
  adminDeleteTheme adminDeleteUser adminGetTeam adminGetUser adminListAudit
  adminListReports adminListTeams adminListUsers adminOpenGroup
  adminResetCampTheme adminResolveReport adminRevokeSessions
  adminSaveCampTheme adminSaveTheme adminSendPasswordReset adminSetGroupQuota
  adminSetGroupSuspended adminSetSuperAdmin adminSetUserDisabled
  adminUpdateConfig adminUpdateGroup adminUpdatePlayer adminUpdateUser
  # #145 (2026-12-01): the OpenStreetMap place search, only ever on dev; the
  # app asks Google's place search itself now.
  searchPlaces
)

log=$(mktemp)
for attempt in 1 2 3; do
  # shellcheck disable=SC2086 # FIREBASE is a command and its arguments
  if $FIREBASE functions:delete "${RETIRED[@]}" --region us-central1 --project "$project" \
    --force --non-interactive 2>&1 | tee "$log"; then
    exit 0
  fi
  # None of them is in the project any more: nothing to do.
  if grep -q 'do not match any existing functions' "$log"; then
    echo "No retired functions left in $project."
    exit 0
  fi
  # As with the deploy: Google's quota can stop it for a minute, and what
  # was deleted is skipped on the next try. Any other failure stops at once.
  if ! grep -qiE 'quota|429|RESOURCE_EXHAUSTED|rate limit' "$log"; then
    exit 1
  fi
  if [ "$attempt" -lt 3 ]; then
    echo "Google's quota stopped the deletions (try $attempt of 3); trying again in 90 seconds."
    sleep 90
  fi
done
exit 1
