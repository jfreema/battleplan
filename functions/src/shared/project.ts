/** The Firebase project this code runs in. */
export function projectId(): string {
  return process.env.GCLOUD_PROJECT ?? JSON.parse(process.env.FIREBASE_CONFIG ?? '{}').projectId ?? 'demo-battleplan';
}

/**
 * What the functions run as: functions-runtime@<project>, which
 * tools/setup_functions_service_account.sh makes with only what they use,
 * in place of the default compute account, an Editor of the whole project
 * (ARCH §6.9, #5). The deploy reads it with the project it's deploying to.
 * It's the whole address, not firebase-tools' short `functions-runtime@`:
 * the deploy's check that the account can read the functions' secrets
 * doesn't widen the short form, and would try to grant it again.
 */
export function runtimeServiceAccount(project: string = projectId()): string {
  return `functions-runtime@${project}.iam.gserviceaccount.com`;
}
