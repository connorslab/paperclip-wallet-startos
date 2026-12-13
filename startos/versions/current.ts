import { IMPOSSIBLE, VersionInfo } from '@start9labs/start-sdk'
export const current = VersionInfo.of({
  version: '0.10.0:24',
  releaseNotes: {
    en_US:
      'Check Knots history and show sync progress before setup. New wallets require a full seed backup check over HTTPS or Tor. Existing wallets do not require seed entry.',
  },
  migrations: { up: async () => {}, down: IMPOSSIBLE },
})
