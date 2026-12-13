import { IMPOSSIBLE, VersionInfo } from '@start9labs/start-sdk'
export const current = VersionInfo.of({
  version: '0.10.0:20',
  releaseNotes: {
    en_US:
      'On-chain balances, UTXOs and addresses now lead the wallet. Review amounts and fees with estimated USD values and open submitted transactions on mempool.guide. Scan payment QR codes on mobile and check remaining blocks on immature mining rewards. Choose Electrs or Fulcrum for new wallets, including pruned variants. The experimental Ark default is now ark.paperclip-xbt.xyz. Existing connections are preserved.',
  },
  migrations: { up: async () => {}, down: IMPOSSIBLE },
})
