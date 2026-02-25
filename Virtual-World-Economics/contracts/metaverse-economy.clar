;; Realm Weave: Virtual World Economic Infrastructure
;; Digital universe coordination layer supporting:
;; 1. Landlords register territory parcels with metadata
;; 2. Architects verify spatial integrity through staking
;; 3. Explorers purchase confirmed virtual real estate
;; 4. Automated royalty distribution for world builders

(define-constant realm-weaver tx-sender)

;; Condition flags
(define-constant cond-permission-denied (err u600))
(define-constant cond-territory-occupied (err u601))
(define-constant cond-territory-unclaimed (err u602))
(define-constant cond-estate-secured (err u603))
(define-constant cond-auction-live (err u604))
(define-constant cond-verification-rejected (err u605))
(define-constant cond-not-architect (err u606))
(define-constant cond-not-landlord (err u607))
(define-constant cond-duplicate-verification (err u608))
(define-constant cond-invalid-auction-duration (err u609))
(define-constant cond-invalid-price-floor (err u610))
(define-constant cond-weaver-only (err u611))
(define-constant cond-bidding-closed (err u612))
(define-constant cond-empty-parcel-id (err u613))
(define-constant cond-empty-terrain-data (err u614))
(define-constant cond-empty-location-hash (err u615))

;; Territory registry
(define-map territory-registry
  { parcel-id: uint }
  {
    landlord: principal,
    parcel-identifier: (string-ascii 64),
    terrain-data: (string-ascii 256),
    location-hash: (string-ascii 256),
    registration-block: uint,
    auction-deadline: uint,
    price-floor: uint,
    winning-bid: uint,
    top-bidder: (optional principal),
    bidding-open: bool,
    estate-secured: bool
  }
)

(define-map architect-verifications
  { parcel-id: uint, architect: principal }
  { verification-stake: uint, verification-block: uint }
)

;; Parcel ID sequence
(define-data-var parcel-sequence uint u1)

;; Weaver commission (3% = 300 basis points)
(define-data-var weaver-commission-rate uint u300)

;; Query interface

(define-read-only (fetch-territory (parcel-id uint))
  (map-get? territory-registry { parcel-id: parcel-id })
)

(define-read-only (fetch-architect-verification (parcel-id uint) (architect principal))
  (map-get? architect-verifications { parcel-id: parcel-id, architect: architect })
)

(define-read-only (territory-registered (parcel-id uint))
  (is-some (fetch-territory parcel-id))
)

(define-read-only (is-bidding-active (parcel-id uint))
  (match (fetch-territory parcel-id)
    territory-data (and 
                     (get bidding-open territory-data)
                     (< block-height (get auction-deadline territory-data))
                   )
    false
  )
)

(define-read-only (next-parcel-id)
  (var-get parcel-sequence)
)

(define-read-only (current-weaver-commission)
  (var-get weaver-commission-rate)
)

(define-read-only (calculate-weaver-fee (sale-price uint))
  (/ (* sale-price (var-get weaver-commission-rate)) u10000)
)

;; Private utilities

(define-private (compute-landlord-proceeds (sale-price uint))
  (- sale-price (calculate-weaver-fee sale-price))
)

(define-private (check-parcel-identifier (identifier (string-ascii 64)))
  (> (len identifier) u0)
)

(define-private (check-terrain-data (terrain (string-ascii 256)))
  (> (len terrain) u0)
)

(define-private (check-location-hash (hash (string-ascii 256)))
  (> (len hash) u0)
)

;; Primary functions

(define-public (register-territory
                (parcel-identifier (string-ascii 64))
                (terrain-data (string-ascii 256))
                (location-hash (string-ascii 256))
                (auction-duration uint)
                (price-floor uint))
  (let ((parcel-id (var-get parcel-sequence))
        (registration-block block-height)
        (auction-deadline (+ block-height auction-duration)))
    (begin
      (asserts! (check-parcel-identifier parcel-identifier) cond-empty-parcel-id)
      (asserts! (check-terrain-data terrain-data) cond-empty-terrain-data)
      (asserts! (check-location-hash location-hash) cond-empty-location-hash)
      (asserts! (> auction-duration u0) cond-invalid-auction-duration)
      (asserts! (> price-floor u0) cond-invalid-price-floor)
      
      (map-set territory-registry
        { parcel-id: parcel-id }
        {
          landlord: tx-sender,
          parcel-identifier: parcel-identifier,
          terrain-data: terrain-data,
          location-hash: location-hash,
          registration-block: registration-block,
          auction-deadline: auction-deadline,
          price-floor: price-floor,
          winning-bid: u0,
          top-bidder: none,
          bidding-open: true,
          estate-secured: false
        }
      )
      
      (var-set parcel-sequence (+ parcel-id u1))
      
      (ok parcel-id)
    )
  )
)

(define-public (verify-territory (parcel-id uint) (verification-stake uint))
  (let ((territory-data (unwrap! (fetch-territory parcel-id) cond-territory-unclaimed)))
    (begin
      (asserts! (get bidding-open territory-data) cond-bidding-closed)
      (asserts! (< block-height (get auction-deadline territory-data)) cond-estate-secured)
      
      (asserts! (if (is-some (get top-bidder territory-data))
                   (> verification-stake (get winning-bid territory-data))
                   (>= verification-stake (get price-floor territory-data)))
               cond-verification-rejected)
      
      (map-set architect-verifications
        { parcel-id: parcel-id, architect: tx-sender }
        { verification-stake: verification-stake, verification-block: block-height }
      )
      
      (map-set territory-registry
        { parcel-id: parcel-id }
        (merge territory-data {
          winning-bid: verification-stake,
          top-bidder: (some tx-sender)
        })
      )
      
      (ok true)
    )
  )
)

(define-public (close-auction (parcel-id uint))
  (let ((territory-data (unwrap! (fetch-territory parcel-id) cond-territory-unclaimed)))
    (begin
      (asserts! (is-eq tx-sender (get landlord territory-data)) cond-not-landlord)
      (asserts! (get bidding-open territory-data) cond-bidding-closed)
      (asserts! (< block-height (get auction-deadline territory-data)) cond-estate-secured)
      
      (map-set territory-registry
        { parcel-id: parcel-id }
        (merge territory-data {
          bidding-open: false,
          auction-deadline: block-height
        })
      )
      
      (ok true)
    )
  )
)

(define-public (delist-territory (parcel-id uint))
  (let ((territory-data (unwrap! (fetch-territory parcel-id) cond-territory-unclaimed)))
    (begin
      (asserts! (is-eq tx-sender (get landlord territory-data)) cond-not-landlord)
      (asserts! (get bidding-open territory-data) cond-bidding-closed)
      (asserts! (is-eq (get winning-bid territory-data) u0) cond-verification-rejected)
      
      (map-set territory-registry
        { parcel-id: parcel-id }
        (merge territory-data { bidding-open: false })
      )
      
      (ok true)
    )
  )
)

;; System administration

(define-public (update-weaver-commission (new-commission-rate uint))
  (begin
    (asserts! (is-eq tx-sender realm-weaver) cond-weaver-only)
    (asserts! (<= new-commission-rate u1000) cond-permission-denied)
    (ok (var-set weaver-commission-rate new-commission-rate))
  )
)