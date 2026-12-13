import { setupManifest } from '@start9labs/start-sdk'
import { long, short } from './i18n'
export const manifest = setupManifest({
  id: 'paperclip-wallet',
  title: 'Paperclip Wallet Beta',
  license: 'MIT',
  packageRepo: 'https://github.com/connorslab/paperclip-wallet-startos',
  upstreamRepo: 'https://github.com/connorslab/paperclip-wallet-app',
  marketingUrl: 'https://ark.paperclip-xbt.xyz/wallet/',
  donationUrl: null,
  description: { short, long },
  volumes: ['main', 'jam', 'jam-rpc', 'jam-public'],
  images: {
    wallet: {
      source: {
        dockerBuild: {
          workdir: './upstream',
          dockerfile: './upstream/deployment/Dockerfile',
          buildArgs: {
            BARK_VERSION: '0.10.0',
            GIT_HASH: 'd1cbdd7f07fe74766e17c383faf51f19b132c91a',
          },
        },
      },
      arch: ['x86_64', 'aarch64'],
    },
    jam: {
      source: {
        dockerBuild: {
          workdir: './upstream',
          dockerfile: './upstream/deployment/jam/Dockerfile',
        },
      },
      arch: ['x86_64', 'aarch64'],
    },
  },
  dependencies: {
    'fulcrum': {
      description: 'Local Electrum index for XBT. Configure the indexer for BLAKE2b.',
      optional: true,
      metadata: {
        title: 'Fulcrum',
        icon: 'https://raw.githubusercontent.com/Start9Labs/fulcrum-startos/HEAD/icon.png',
      },
    },
    'fulcrum-pruned': {
      description: 'Local Electrum index for XBT. Configure the indexer for BLAKE2b.',
      optional: true,
      metadata: {
        title: 'Fulcrum Pruned',
        icon: 'https://raw.githubusercontent.com/paulscode/fulcrum-pruned/HEAD/dep-icon.png',
      },
    },
    'electrs': {
      description: 'Local Electrum index for XBT. Configure the indexer for BLAKE2b.',
      optional: true,
      metadata: {
        title: 'Electrs',
        icon: 'https://raw.githubusercontent.com/Start9Labs/electrs-startos/HEAD/icon.svg',
      },
    },
    'electrs-pruned': {
      description: 'Local Electrum index for XBT. Configure the indexer for BLAKE2b.',
      optional: true,
      metadata: {
        title: 'Electrs Pruned',
        icon: 'https://raw.githubusercontent.com/paulscode/electrs-pruned-startos/HEAD/dep-icon.png',
      },
    },
    'knots-blake2b': {
      description: 'Use the installed Blake2b node for wallet RPC.',
      optional: true,
      metadata: {
        title: 'Knots (BLAKE2b) Companion',
        icon: 'https://raw.githubusercontent.com/paulscode/knots-blake2b-startos/main/dep-icon.png',
      },
    },
  },
})
