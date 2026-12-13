import { IMPOSSIBLE, VersionInfo } from '@start9labs/start-sdk'
export const current = VersionInfo.of({
  version: '0.10.0:21',
  releaseNotes: {
    en_US:
      'Fixes creation and restore when Tor starts before wallet setup. Upgrade in place after backing up and finishing any payments or CoinJoins. Retry setup only if no wallet exists. Existing Tor state stays on the same volume.',
  },
  migrations: { up: async () => {}, down: IMPOSSIBLE },
})
