
# Escrow Service Contract

## Overview

The **Escrow Service Contract** is a decentralized and trustless escrow system built with **Clarity** on the Stacks blockchain. It is designed to support **multi-party escrows, milestone-based payments, dispute resolution, and automated releases** with an emphasis on **security, transparency, and gas optimization**.

This contract provides buyers and sellers with a secure environment for peer-to-peer transactions, reducing fraud risks while offering arbitration mechanisms for conflict resolution.

---

## ✨ Features

* **Multi-party Escrow Support** – Enables flexible buyer-seller agreements.
* **Milestone Payments** – Supports staged payments for long-term projects.
* **Automated Releases** – Optional auto-release of funds after escrow expiry.
* **Dispute Resolution** – Neutral arbitrators can resolve disputes with different outcomes (buyer win, seller win, or split).
* **Reputation Tracking** – Buyers, sellers, and arbitrators accumulate stats and scores over time.
* **Service Fee Model** – Contract charges a configurable percentage fee (default **1%**) for sustainability.
* **Admin Controls** – Emergency pause/unpause and arbitrator management.
* **Gas Optimization** – Efficient data structures and state updates for low transaction costs.

---

## 🛠 Contract Structure

### Constants

* **Error codes** for clear failure handling.
* **Escrow states**: `CREATED`, `FUNDED`, `RELEASED`, `REFUNDED`, `DISPUTED`, `RESOLVED`.
* **Dispute outcomes**: Buyer, Seller, Split.
* **Service configurations**: Escrow duration limits, dispute periods, service fees.

### Data Maps

* **`escrows`** – Stores escrow agreements.
* **`escrow-milestones`** – Tracks staged payments in milestone-based contracts.
* **`disputes`** – Records disputes, evidence, and arbitrator decisions.
* **`authorized-arbitrators`** – Registry of approved arbitrators.
* **`user-stats`** – Tracks reputation metrics for buyers, sellers, and arbitrators.

### Core Functions

#### Public Functions

* `create-escrow` → Create a new escrow contract.
* `fund-escrow` → Buyer funds escrow.
* `release-funds` → Buyer or auto-release mechanism releases funds to seller.
* `refund-escrow` → Refund buyer (expired or disputed cases).
* `initiate-dispute` → Start dispute process.
* `submit-evidence` → Submit evidence for active disputes.
* `register-arbitrator` → Register new arbitrator (admin only).
* `pause-service` / `unpause-service` → Emergency admin controls.

#### Read-only Functions

* `get-escrow` → Fetch details of an escrow.
* `get-dispute` → Retrieve dispute information.
* `get-user-stats` → Check user reputation and stats.
* `get-arbitrator-info` → Retrieve arbitrator data.
* `get-service-stats` → View platform-wide metrics.
* `get-multiple-escrows` → Batch query for multiple escrows.

---

## ⚡ Security & Optimization

* **Owner-only modifiers** for admin actions.
* **Service pause mechanism** for emergencies.
* **Arbitrator validation** ensures only authorized entities resolve disputes.
* **Strict parameter validation** for escrow creation.
* **Fee calculation optimization** for lower gas costs.
* **Reputation system** discourages malicious behavior and incentivizes fair play.

---

## 🚀 Usage Flow

1. **Buyer creates escrow** with seller details, description, expiry, and (optional) arbitrator.
2. **Buyer funds escrow** with amount + service fee.
3. **Seller delivers work/product**.
4. **Buyer releases funds** OR contract auto-releases after expiry.
5. **If disputes arise**:

   * A dispute is initiated by either party.
   * Evidence is submitted.
   * Arbitrator resolves case with one of three outcomes.
6. **Refunds** are processed when expiry passes (no auto-release) or through dispute resolution.

---

## 📊 Service Statistics

The contract tracks:

* Total escrows created
* Total escrow volume handled
* Fees collected
* Active/paused state

---

## 🔐 Admin Controls

* **Register Arbitrators**: Add trusted arbitrators with fee structures.
* **Pause/Unpause Service**: Protect users in emergencies.
* **Fee Management**: Collected service fees are transferred to contract owner.

---

## 📌 Example Use Cases

* Freelance work payments with milestone releases.
* Peer-to-peer goods/services trade.
* Secure NFT or digital asset transfers.
* Vendor agreements with staged payouts.

---

## ✅ Requirements

* Deployed on the **Stacks blockchain**.
* Funded with sufficient STX for escrow creation and dispute handling.
* Arbitrators must be pre-registered to resolve disputes.

