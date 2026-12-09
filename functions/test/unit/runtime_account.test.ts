import { afterEach, describe, expect, it, vi } from 'vitest';
import { runtimeServiceAccount } from '../../src/shared/project.js';

// The functions run as an account of their own, not the default compute
// account (ARCH §6.9, #5; tools/setup_functions_service_account.sh).

describe('runtimeServiceAccount', () => {
  const saved = { GCLOUD_PROJECT: process.env.GCLOUD_PROJECT, FIREBASE_CONFIG: process.env.FIREBASE_CONFIG };
  afterEach(() => {
    for (const [name, value] of Object.entries(saved)) {
      if (value === undefined) delete process.env[name];
      else process.env[name] = value;
    }
    vi.resetModules();
  });

  it('is functions-runtime in the project, by its whole address', () => {
    expect(runtimeServiceAccount('battleplan-prod')).toBe('functions-runtime@battleplan-prod.iam.gserviceaccount.com');
    expect(runtimeServiceAccount('battleplan-dev-ecce4')).toBe(
      'functions-runtime@battleplan-dev-ecce4.iam.gserviceaccount.com',
    );
  });

  it('is what the functions are told to run as, for the project being deployed', async () => {
    // The deploy reads the built CommonJS, where setGlobalOptions runs
    // before the handlers are declared; here, under ESM, the handlers come
    // first, so the call itself is what's checked.
    vi.resetModules();
    const calls: unknown[] = [];
    vi.doMock('firebase-functions/v2', async (original) => ({
      ...(await original<typeof import('firebase-functions/v2')>()),
      setGlobalOptions: (options: unknown) => calls.push(options),
    }));
    process.env.GCLOUD_PROJECT = 'battleplan-prod';
    // The Storage trigger needs a bucket name to be declared at all.
    process.env.FIREBASE_CONFIG = JSON.stringify({ projectId: 'battleplan-prod', storageBucket: 'battleplan-prod.firebasestorage.app' });
    await import('../../src/index.js');
    expect(calls).toEqual([
      expect.objectContaining({ serviceAccount: 'functions-runtime@battleplan-prod.iam.gserviceaccount.com' }),
    ]);
    vi.doUnmock('firebase-functions/v2');
  });
});
