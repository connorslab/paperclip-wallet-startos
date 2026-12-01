import { IMPOSSIBLE, VersionInfo } from '@start9labs/start-sdk'
export const current = VersionInfo.of({
  version: '0.10.0:17',
  releaseNotes: {
    en_US:
      'Recover missing payment references from the exact original review and check uncertain payments after a restart. Jars now identifies cold fidelity-bond withdrawals that XBT SeedSigner cannot sign.',
  },
  migrations: { up: async () => {}, down: IMPOSSIBLE },
})
