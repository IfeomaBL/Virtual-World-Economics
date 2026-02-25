# Realm Weave: Virtual World Economic Infrastructure

Realm Weave is a decentralized economic coordination layer for virtual worlds built with Clarity on the Stacks blockchain.

It enables:

1. Landlords to register digital land parcels with structured metadata  
2. Architects to verify parcel integrity by staking  
3. Explorers to participate in competitive bidding  
4. Automated commission calculation for the realm weaver  

---

## 🚀 Overview

Realm Weave creates a transparent marketplace for virtual real estate by combining:

- On-chain parcel registration
- Time-bound auctions
- Competitive staking-based verification
- Commission-based revenue model

All logic is fully enforced on-chain using Clarity smart contracts.

---

## 🏗 Core Architecture

### 1. Territory Registry

Each parcel is stored in `territory-registry` with:

- Landlord (owner)
- Parcel identifier
- Terrain metadata
- Location hash
- Auction deadline
- Price floor
- Current winning bid
- Top bidder
- Auction status
- Estate secured flag

Each parcel is uniquely identified by `parcel-id`.

---

### 2. Architect Verifications

Architects stake to verify territory value and compete through increasing bids.

Stored in `architect-verifications`:

- Parcel ID
- Architect principal
- Verification stake
- Block height of verification

The highest stake becomes the winning bid.

---

### 3. Commission Model

Realm Weaver earns a commission on successful sales.

- Default commission: **3% (300 basis points)**
- Stored in `weaver-commission-rate`
- Capped at 10% (1000 basis points)

Commission formula:

```
weaver_fee = (sale_price * commission_rate) / 10000
landlord_proceeds = sale_price - weaver_fee
```

---

## 📦 Data Structures

### Territory Registry Map

```
territory-registry
{ parcel-id: uint } => {
    landlord: principal,
    parcel-identifier: string(64),
    terrain-data: string(256),
    location-hash: string(256),
    registration-block: uint,
    auction-deadline: uint,
    price-floor: uint,
    winning-bid: uint,
    top-bidder: optional principal,
    bidding-open: bool,
    estate-secured: bool
}
```

---

### Architect Verifications Map

```
architect-verifications
{ parcel-id: uint, architect: principal } => {
    verification-stake: uint,
    verification-block: uint
}
```

---

## 🔄 Contract Workflow

### Step 1: Register Territory

`register-territory(...)`

Landlord submits:

- Parcel identifier
- Terrain data
- Location hash
- Auction duration
- Minimum price floor

Validations:
- All metadata must be non-empty
- Auction duration > 0
- Price floor > 0

Returns:
```
(ok parcel-id)
```

---

### Step 2: Verify Territory (Bid)

`verify-territory(parcel-id, verification-stake)`

Architects must:

- Bid at least price floor (if first bid)
- Outbid current winning bid (if existing bid)
- Submit before auction deadline
- Auction must still be open

Updates:
- winning-bid
- top-bidder

Returns:
```
(ok true)
```

---

### Step 3: Close Auction

`close-auction(parcel-id)`

Only landlord can:

- Close auction before deadline
- Freeze bidding

Returns:
```
(ok true)
```

---

### Step 4: Delist Territory

`delist-territory(parcel-id)`

Landlord can delist only if:

- No winning bid exists
- Auction still open

Returns:
```
(ok true)
```

---

### Step 5: Update Commission (Admin Only)

`update-weaver-commission(new-rate)`

Only `realm-weaver` may:

- Modify commission rate
- Must be ≤ 1000 basis points (10%)

Returns:
```
(ok new-rate)
```

---

## 🔍 Read-Only Functions

| Function | Description |
|----------|------------|
| `fetch-territory(parcel-id)` | Returns territory data |
| `fetch-architect-verification(parcel-id, architect)` | Returns architect stake |
| `territory-registered(parcel-id)` | Checks if parcel exists |
| `is-bidding-active(parcel-id)` | Checks if auction is active |
| `next-parcel-id()` | Returns next parcel ID |
| `current-weaver-commission()` | Returns commission rate |
| `calculate-weaver-fee(sale-price)` | Calculates commission |

---

## ⚠️ Error Codes

| Code | Meaning |
|------|--------|
| u600 | Permission denied |
| u601 | Territory occupied |
| u602 | Territory unclaimed |
| u603 | Estate secured |
| u604 | Auction live |
| u605 | Verification rejected |
| u606 | Not architect |
| u607 | Not landlord |
| u608 | Duplicate verification |
| u609 | Invalid auction duration |
| u610 | Invalid price floor |
| u611 | Weaver only |
| u612 | Bidding closed |
| u613 | Empty parcel ID |
| u614 | Empty terrain data |
| u615 | Empty location hash |

---

## 🛡 Security Properties

- Time-bound auction enforcement
- Strict minimum bid requirements
- Landlord-only administrative controls
- Commission cap enforcement
- On-chain state validation

---

## 📈 Economic Design

Realm Weave introduces:

- Competitive verification through staking
- Transparent bid escalation
- Controlled supply of virtual land
- Sustainable commission-based model

This design discourages spam listings and ensures economic commitment from participants.

---

## 🧪 Suggested Testing Scenarios

1. Register parcel with valid metadata
2. Attempt registration with empty strings
3. First bid equals price floor
4. Outbid previous bidder
5. Attempt late bid after deadline
6. Close auction early
7. Delist with no bids
8. Attempt unauthorized commission update

- Staking-based verification
- Commission distribution
- Strong permission controls

Built entirely in Clarity for predictable, secure execution on Stacks.
