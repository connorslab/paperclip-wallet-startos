import { IMPOSSIBLE, VersionInfo } from '@start9labs/start-sdk'
export const current = VersionInfo.of({
  version: '0.10.0:18',
  releaseNotes: {
    en_US:
      'Jars verifies the phone pairing endpoint against the host certificate before creating a QR code. Existing wallet and Jars data carry forward.',
  },
  migrations: { up: async () => {}, down: IMPOSSIBLE },
})
