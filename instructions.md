# Paperclip Wallet · Beta

Revision 0.10.0:24 shows the number of blocks left while Paperclip prepares transaction history. Leave Knots and Paperclip running until the check passes.

For a new wallet, use HTTPS or Tor. Write down each seed word in order. Type all the words from your backup to verify them before the wallet is saved. Stay on the setup page until you finish. Existing wallets do not require seed entry. Never give the words to support.

You can choose confirmed coins from **UTXOs → Send from coins** or **Send → Choose coins**. Send Max deducts the fee from only those coins. Review the inputs, change and network fee. Combining coins can link addresses. Choose **Use automatic** to return to automatic selection.

Press Enter after entering your Jars password to unlock. Compare maker fees at your minimum without changing your settings. Open Lightning to set up CLN or LND and choose direct or Tor access.

The wallet opens the on-chain card on native SegWit. Select **Taproot** on the same card for existing Taproot funds and addresses. Switching changes which account you send from and receive into. It never moves funds. Immature mining rewards show the remaining block wait and flag extended coinbase maturity (CBM).

This update also fixes a fresh install error involving `/data/wallet/tor`. Back up the complete app and wait for payments and CoinJoins to finish before updating in place. If setup is still pending after the update, retry creation or restore. Leave existing files intact.

The wallet opens on your on-chain balance. Review the recipient, network fee and total before you send. USD estimates use cached XBT.live prices. After submitting, check **Activity** for confirmation. **View on mempool.guide** shares that transaction ID with the explorer. If the result is uncertain, check its saved status before trying again.

Jars shows how much one jar can offer after allowing for maker change. Review the minimum under maker setup and check the order book for your offer. In **Jars → Pair a phone**, choose your server address and scan the new code from the mobile wallet.

Check the Paperclip Ark service's live status before funding. Start with a small
amount. This app is for Bitcoin Blake2b (XBT); SHA-256 BTC nodes are incompatible.

1. For PaulsCode's installed **Knots (BLAKE2b) Companion**, choose it under
   **Actions → Node connection**. For a local XBT indexer, select **Fulcrum** or **Electrs**, including the
   pruned version if installed. Set the indexer to the XBT chain and let it
   sync first. For an external server, choose **Manual RPC or Electrum**.
   Start the app.
   Use **Actions → Show wallet access token**. Keep it private.
2. Open the wallet interface and paste the token.
3. Keep `https://ark.paperclip-xbt.xyz` as the Ark server. Select XBT mainnet and
   check the selected server. A local indexer shows its name. For manual
   Electrum, specify the server URL and port. Onion addresses use Tor.
   Jars needs the Knots companion even if the main wallet uses an indexer.
   Existing wallets keep their saved connection.
4. Back up the complete app data before funding. A seed alone cannot restore all
   Ark recovery state. Track expiry deadlines.

Automatic VTXO refresh runs while the wallet service is online. Closing a browser
does not stop it. Refresh needs the Ark server and blockchain connection and may
cost fees. Stopping the service stops maintenance. Withdrawals and emergency exits
remove the affected VTXOs from refresh eligibility.

An installed node with a synchronized transaction index is used directly. A pruned
installed node automatically uses the bundled private adapter; wait for indexing
before creating the wallet. For a manually configured pruned backend, follow
[the adapter guide](https://github.com/connorslab/paperclip-wallet-app/blob/main/deployment/BUNDLED-PRUNED.md).
Use the service container named `wallet`; run its helper as uid 1000. Indexing
must finish before creation. The adapter and its index stop and persist with the app.

Stop the service before a manual full-volume backup. Do not copy only the seed
or one SQLite file from a running wallet. Keep the complete wallet and recovery
data. Do not run two instances from the same backup. Restore acceptance testing
on a StartOS device remains pending for this beta.

## Test candidate 0.10.0:7

This is a test update, not the completed major release. It adds direct CLN/LND
connections, improved payment status, Bridge status, QR signing and new navigation.
It also includes reusable BOLT12 Bridge offers, reviewed Jars payments and bonds,
and current recovery fixes. Compact cards and toolbars reduce scrolling.
Jars is integrated and enabled by default. It uses your installed Knots (BLAKE2b)
Companion automatically without changing your main wallet connection. Open Jars,
choose a wallet name and password, and back up its recovery words. Existing Jars
wallets open at unlock instead. No separate JoinBlaket app or setup link is needed.
If you previously disabled Jars explicitly, that choice is preserved; the Jars
wallet service action can re-enable it.
If creation is interrupted, check that same wallet before retrying. Recovery
words do not replace a complete host backup; paired phones cannot export them.
Create a complete StartOS wallet backup, then install the supplied signed package
as an update to the existing wallet. Do not uninstall or reset the wallet.
Check the existing balance, history and saved connections before using new features.
If a payment status is uncertain, check that payment rather than sending again.

## Update to 0.10.0

Update the existing wallet from the Paperclip registry; do not uninstall it.
This update integrates Bark 0.8.1 payment recovery, authentication, parsing, and
signing improvements while retaining the node connection fixes from 0.9.3.
Saved connections, keys, and funded recovery are preserved. Back up the complete
wallet first, and do not downgrade with pending payments or exits.
If a balance remains unavailable, check the node connection and indexing status
in Settings. An unavailable balance is not a zero balance.

## Wallet 0.8.3

Compatible servers check Lightning invoices before committing Ark funds. Eligible
failures before payment dispatch can receive an ASP-funded reimbursement. Keep the
wallet online to finish pending reimbursements. A payment being initiated does not
mean it has settled; check its final status. Recovery reserves remain funded.
Back up the complete app before upgrading and do not downgrade while a transfer or
reimbursement is pending. Older wallets may see the same eligible reimbursement as
a separate incoming Ark payment after syncing with an updated ASP.

Lightning sends now choose inputs that can form valid HTLCs and change after
recovery reserves. Enter an amount to review the estimated total before paying.
If no usable combination exists, refresh eligible inputs or add Ark funds.
The wallet does not automatically retry payments or consolidate funds.

Lightning now has a reusable BOLT12 offer. Keep the wallet service online to
answer new invoice requests; closing the browser is fine. Disabling an offer
stops new requests but preserves payments already issued. The ASP must support
reusable receiving. Existing BOLT11 payments continue to work.

Receive cards display QR codes generated locally. The On-chain page can sign
and verify exact messages with wallet-owned Taproot addresses using BIP322-simple.
Review the complete message before signing. This does not broadcast a transaction.

Back up the complete app before upgrading. After creating an offer, do not
downgrade to an older wallet binary; it cannot read the new offer checkpoint.

Use VTXOs & recovery to inspect spendable and locked funds, expiry block heights,
and refresh controls. Keep the service online for automatic maintenance.
The optional tab session survives page reloads; select Lock to clear it.
Emergency exit tools remain separate from routine refresh.

## Not independently audited

Paperclip Wallet and its Ark integration have not received an independent
security audit. Experimental software, no warranty. Tests do not guarantee
security or recovery. Bugs can cause loss of funds. Use only amounts you can
afford to lose.

Ark transfers show the recovery reserve and total balance reduction before
confirmation. A higher send-time cost requires a new review. Quotes do not
reserve funds. Recovery reserves are not separately refundable deposits.

## 0.8.2 recovery allocation update

Reduces ordinary Ark-to-Ark recovery allocations by 33.5% on compatible servers: 2,660 sats without change or 3,990 with change for one input. Preserves funded unilateral recovery and compatibility with older servers and recipients. Lightning reserves are unchanged. Back up the complete wallet before upgrading; do not downgrade with pending transfers. Beta, not independently audited.


## 0.9.0 recovery allocation

An ordinary one-input Ark send allocates 1,056 sats without change or 1,584 sats
with change on a compatible server, about 60% less than 0.8.3. This is recovery
funding, not a separate service fee. More inputs can cost more. Lightning and tree
recovery budgets are unchanged. Review the total before confirming a payment.

## Connection and payment status

Sign-in does not wait for the XBT node. If a balance is unavailable, use Settings
→ Check connections. After a UTXO snapshot import, the node can reach the latest
block while historical validation and transaction indexing are still running.
Leave the node online; wallet operations may remain unavailable until it finishes.

A green result means the wallet reports completion. On-chain submission still
needs confirmations. If the result is unknown after an interruption, check Activity
and payment status before trying again. The wallet never automatically resends it.


## Jars in this test candidate

After selecting your installed Knots (BLAKE2b) node, use the **Jars wallet**
action to run the included JoinBlaket wallet. It has separate keys and five jars;
you do not need to install a separate Jam package for this candidate. Wait for
its local Jars listener to become ready before opening Jars in Paperclip.

Changing this setting restarts Paperclip. Finish active operations first.
Disabling Jars keeps its files for later recovery. Always back up the complete
Paperclip service, including its Jars volumes; a main-wallet seed does not back
up the separate Jam wallet. Mobile pairing and full host backup restoration
still require acceptance before release. Do not expose the raw Jam API publicly.


The candidate also supports **Jars → Pair a phone** for a running, unlocked Jam
wallet. Use the Paperclip HTTPS/onion address, scan the private code in mobile
Jars, review its wallet and scope, then verify/save. Access covers receiving,
maker controls and status for up to 30 days; it does not grant main-wallet
access, key export or payments. Individual devices can be revoked on the host.
Jam lock/restart invalidates pairing sessions; unlock and create a new pairing.
No raw Jam API port is exposed. Actual host pairing/Tor/TLS and restore tests
remain required, as do first-run wallet creation and reviewed Jam payment flows.

Tor phone pairing uses **Jars → Pair a phone → Tor**. When StartOS already
publishes an onion address for Paperclip's Web Interface, the package supplies
that address to the pairing form even when the browser uses the LAN address.
If none is published, enable Tor for that interface through StartOS or use a
reachable HTTPS address. This package does not change the host's Tor settings.
The phone starts embedded Tor automatically after review. No raw Jam API port
or main-wallet credential is shared. Installed Tor pairing remains a test gate.

## Jars order book

Open **Jars → Order book** to browse your host’s current offers. Compare a CoinJoin
amount, sort by fee or capacity, and filter for verified bonded offers covering
that amount. Refresh when the snapshot is stale. Browsing does not start a maker,
change your maker fee or send a payment. Updated paired mobile apps can read the
same book over Tor.

## Startup fix in test package 0.10.0:10

If the previous test package failed to start with `ERR_INVALID_URL` for an IPv6
address containing `%`, update the existing Paperclip service with this corrected
package. It skips that address during optional Tor pairing discovery. Keep IPv6
and your saved connections unchanged; do not uninstall or reset the wallet.
A valid published onion address is still used when available.


HTTPS phone pairing now includes the host certificate automatically in new QR
codes. In **Jars → Pair a phone**, choose HTTPS to connect over your home network,
or use the published Tor address to connect away from home. The package uses the
StartOS public root CA to verify the actual HTTPS certificate before creating the
code. It never disables TLS checks. Older codes missing a fingerprint must be
replaced; no phone-wide certificate installation is required. Manual certificate
settings are available for custom hosts. Optional certificate discovery failures
leave the wallet running and offer Tor or a separately verified fingerprint.
