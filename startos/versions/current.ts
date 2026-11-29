import { IMPOSSIBLE, VersionInfo } from '@start9labs/start-sdk'
export const current = VersionInfo.of({
  version: '0.10.0:16',
  releaseNotes: {
    en_US:
      'Checks the Ark funding input limit before showing a signing QR. Jars identifies fidelity bonds that require a different withdrawal key.',
  },
  migrations: { up: async () => {}, down: IMPOSSIBLE },
})
