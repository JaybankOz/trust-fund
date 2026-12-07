# Trust Fund

Crowdfunding and proof-of-work payment in one flow, built for the QDay Aevum Builder Challenge #1 (Crowdfunding track) on Aevum Testnet.

## Problem

When someone raises money online, backers have to trust that the person will actually do the work. When someone does work for pay, they have to trust they will actually get paid. Trust Fund removes that trust problem by holding the money in a smart contract.

## How it works

A creator starts a fundraiser in tUSD8 with a target, a deadline, a payee address, and 1 to 5 goals with their own payouts. Backers fund it, and the money stays locked in the contract. Then there are two payout modes.

**Trust mode.** The recipient must submit proof (an image or file) for each goal. Backers see the proof and vote yes or no, with vote weight equal to their contribution. A goal payout is released to the payee only when yes votes exceed half of the total raised. If the goal is missed, or a proof vote fails, backers can claim a refund.

**No proof mode.** The recipient is paid whatever was raised once the deadline passes, with no refund, even if the target was missed.

## Architecture

- `contracts/MilestoneFunding.sol` — the whole flow in one contract: create a project, contribute, finalize, submit proof, vote, release a milestone, refund. No owner, reentrancy guard, overfunding cap so total raised can never exceed the goal.
- `frontend/index.html` — a single page app (vanilla HTML, CSS and JavaScript, ethers v6). Connect MetaMask, switch to Aevum Testnet, sign in, create a project, browse projects in a sideways row, open a project to contribute, finalize, submit proof, vote, release or claim a refund.

Projects live onchain, so anyone opening the page sees the same live projects. No backend or database is needed. Proof images are uploaded to Pomf with Catbox as a fallback, or pasted as a link.

## Deployed contract (Aevum Testnet)

- Network: QDay Aevum Testnet, chain ID 44005
- Contract: `0x4877DD15226A487Ceb804BF0C6a35B21F4CC6959` (MilestoneFunding v4, verified)
- Token: tUSD8 `0x456569838f1d43009A91ebA4263147Afd7233483` (6 decimals)
- RPC: `https://rpc-test.qday.info`
- Explorer: `https://explorer-test.qday.info`
- Faucet: `https://faucet.qday.info`

## Try it

1. Get tQDAY and tUSD8 from the faucet above.
2. Open `frontend/index.html` in a browser, or deploy it on any static host (for example Vercel with Root Directory set to `frontend`, or Netlify).
3. Connect MetaMask. It will prompt you to add and switch to Aevum Testnet, then ask you to sign a free sign-in message.
4. Create a project, contribute to it from its card, wait for the deadline, then finalize it. For a trust project, submit proof for a goal, vote on it as a backer, and release the payout.

## Technologies

Solidity 0.8.34, ethers v6, vanilla HTML/CSS/JavaScript, Aevum Testnet, tUSD8.

## License

MIT. See `LICENSE`.
