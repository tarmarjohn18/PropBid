;; title: propbid
;; version:
;; summary:
;; description:
;; PropBid - Blockchain Real Estate Auction Platform
;; A transparent, decentralized platform for auctioning real estate properties

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-auction-ended (err u104))
(define-constant err-auction-active (err u105))
(define-constant err-not-highest-bidder (err u106))
(define-constant err-insufficient-bid (err u107))
(define-constant err-not-property-owner (err u108))
(define-constant err-has-bids (err u109))
(define-constant err-already-finalized (err u110))
(define-constant err-auction-not-ended (err u111))
(define-constant err-transfer-failed (err u112))
(define-constant err-platform-paused (err u113))
(define-constant err-invalid-duration (err u114))

;; Data Variables
(define-data-var property-id-nonce uint u0)
(define-data-var platform-fee-percent uint u250) ;; 2.5% (in basis points: 250/10000)
(define-data-var platform-paused bool false)
(define-data-var total-properties-listed uint u0)
(define-data-var total-auctions-completed uint u0)
(define-data-var total-volume-traded uint u0)

;; Data Maps
(define-map properties
  { property-id: uint }
  {
    seller: principal,
    property-address: (string-ascii 256),
    property-size: uint,
    minimum-bid: uint,
    current-highest-bid: uint,
    current-highest-bidder: (optional principal),
    auction-start-block: uint,
    auction-end-block: uint,
    total-bids: uint,
    status: (string-ascii 20),
    finalized: bool
  }
)

(define-map bid-history
  { property-id: uint, bid-index: uint }
  {
    bidder: principal,
    bid-amount: uint,
    bid-block: uint
  }
)

(define-map user-stats
  { user: principal }
  {
    properties-listed: uint,
    auctions-won: uint,
    total-bids-placed: uint,
    total-spent: uint
  }
)

(define-map property-ownership
  { property-id: uint }
  { owner: principal }
)

;; Private Helper Functions
(define-private (is-property-owner (property-id uint) (caller principal))
  (match (map-get? properties { property-id: property-id })
    property (is-eq (get seller property) caller)
    false
  )
)

(define-private (is-auction-ended (property-id uint))
  (match (map-get? properties { property-id: property-id })
    property (>= stacks-block-height (get auction-end-block property))
    false
  )
)

(define-private (is-auction-ongoing (property-id uint))
  (match (map-get? properties { property-id: property-id })
    property (
      and
        (>= stacks-block-height (get auction-start-block property))
        (< stacks-block-height (get auction-end-block property))
        (is-eq (get status property) "active")
    )
    false
  )
)

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percent)) u10000)
)

(define-private (update-user-stats-listing (user principal))
  (let
    (
      (current-stats (default-to 
        { properties-listed: u0, auctions-won: u0, total-bids-placed: u0, total-spent: u0 }
        (map-get? user-stats { user: user })
      ))
    )
    (map-set user-stats
      { user: user }
      (merge current-stats { properties-listed: (+ (get properties-listed current-stats) u1) })
    )
  )
)

(define-private (update-user-stats-bidding (user principal) (amount uint))
  (let
    (
      (current-stats (default-to 
        { properties-listed: u0, auctions-won: u0, total-bids-placed: u0, total-spent: u0 }
        (map-get? user-stats { user: user })
      ))
    )
    (map-set user-stats
      { user: user }
      (merge current-stats { 
        total-bids-placed: (+ (get total-bids-placed current-stats) u1),
        total-spent: (+ (get total-spent current-stats) amount)
      })
    )
  )
)

(define-private (update-user-stats-winning (user principal))
  (let
    (
      (current-stats (default-to 
        { properties-listed: u0, auctions-won: u0, total-bids-placed: u0, total-spent: u0 }
        (map-get? user-stats { user: user })
      ))
    )
    (map-set user-stats
      { user: user }
      (merge current-stats { auctions-won: (+ (get auctions-won current-stats) u1) })
    )
  )
)

;; Public Functions

;; List a new property for auction
(define-public (list-property (property-address (string-ascii 256)) (property-size uint) (minimum-bid uint) (auction-duration uint))
  (let
    (
      (new-property-id (+ (var-get property-id-nonce) u1))
      (start-block stacks-block-height)
      (end-block (+ stacks-block-height auction-duration))
    )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (> minimum-bid u0) err-invalid-amount)
    (asserts! (> auction-duration u0) err-invalid-duration)
    (asserts! (> property-size u0) err-invalid-amount)
    
    (map-set properties
      { property-id: new-property-id }
      {
        seller: tx-sender,
        property-address: property-address,
        property-size: property-size,
        minimum-bid: minimum-bid,
        current-highest-bid: u0,
        current-highest-bidder: none,
        auction-start-block: start-block,
        auction-end-block: end-block,
        total-bids: u0,
        status: "active",
        finalized: false
      }
    )
    
    (var-set property-id-nonce new-property-id)
    (var-set total-properties-listed (+ (var-get total-properties-listed) u1))
    (update-user-stats-listing tx-sender)
    
    (ok new-property-id)
  )
)

;; Place a bid on a property
(define-public (place-bid (property-id uint) (bid-amount uint))
  (let
    (
      (property (unwrap! (map-get? properties { property-id: property-id }) err-not-found))
      (current-highest (get current-highest-bid property))
      (minimum-required (if (> current-highest u0) 
        (+ current-highest u1000000) ;; Minimum increment of 1 STX
        (get minimum-bid property)
      ))
      (previous-bidder (get current-highest-bidder property))
      (bid-index (get total-bids property))
    )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (is-auction-ongoing property-id) err-auction-ended)
    (asserts! (>= bid-amount minimum-required) err-insufficient-bid)
    (asserts! (not (is-eq tx-sender (get seller property))) err-owner-only)
    
    ;; Transfer bid amount from bidder
    (unwrap! (stx-transfer? bid-amount tx-sender (as-contract tx-sender)) err-transfer-failed)
    
    ;; Refund previous highest bidder if exists
    (match previous-bidder
      prev-bidder (unwrap! (as-contract (stx-transfer? current-highest tx-sender prev-bidder)) err-transfer-failed)
      true
    )
    
    ;; Record bid in history
    (map-set bid-history
      { property-id: property-id, bid-index: bid-index }
      {
        bidder: tx-sender,
        bid-amount: bid-amount,
        bid-block: stacks-block-height
      }
    )
    
    ;; Update property with new highest bid
    (map-set properties
      { property-id: property-id }
      (merge property {
        current-highest-bid: bid-amount,
        current-highest-bidder: (some tx-sender),
        total-bids: (+ bid-index u1)
      })
    )
    
    (update-user-stats-bidding tx-sender bid-amount)
    
    (ok true)
  )
)

;; Finalize auction and transfer property to winner
(define-public (finalize-auction (property-id uint))
  (let
    (
      (property (unwrap! (map-get? properties { property-id: property-id }) err-not-found))
      (winning-bid (get current-highest-bid property))
      (winner (unwrap! (get current-highest-bidder property) err-not-highest-bidder))
      (seller (get seller property))
      (platform-fee (calculate-platform-fee winning-bid))
      (seller-amount (- winning-bid platform-fee))
    )
    (asserts! (not (get finalized property)) err-already-finalized)
    (asserts! (is-auction-ended property-id) err-auction-not-ended)
    (asserts! (> winning-bid u0) err-invalid-amount)
    
    ;; Transfer funds to seller (minus platform fee)
    (unwrap! (as-contract (stx-transfer? seller-amount tx-sender seller)) err-transfer-failed)
    
    ;; Transfer platform fee to contract owner
    (unwrap! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)) err-transfer-failed)
    
    ;; Update property status
    (map-set properties
      { property-id: property-id }
      (merge property {
        status: "sold",
        finalized: true
      })
    )
    
    ;; Record ownership transfer
    (map-set property-ownership
      { property-id: property-id }
      { owner: winner }
    )
    
    (var-set total-auctions-completed (+ (var-get total-auctions-completed) u1))
    (var-set total-volume-traded (+ (var-get total-volume-traded) winning-bid))
    (update-user-stats-winning winner)
    
    (ok true)
  )
)

;; Cancel a listing (only before first bid)
(define-public (cancel-listing (property-id uint))
  (let
    (
      (property (unwrap! (map-get? properties { property-id: property-id }) err-not-found))
    )
    (asserts! (is-property-owner property-id tx-sender) err-not-property-owner)
    (asserts! (is-eq (get total-bids property) u0) err-has-bids)
    (asserts! (not (get finalized property)) err-already-finalized)
    
    (map-set properties
      { property-id: property-id }
      (merge property { status: "cancelled" })
    )
    
    (ok true)
  )
)

;; Update platform fee (owner only)
(define-public (update-platform-fee (new-fee-percent uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee-percent u1000) err-invalid-amount) ;; Max 10%
    (var-set platform-fee-percent new-fee-percent)
    (ok true)
  )
)

;; Pause/unpause platform (owner only)
(define-public (toggle-platform-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set platform-paused (not (var-get platform-paused)))
    (ok (var-get platform-paused))
  )
)

;; Read-only Functions

(define-read-only (get-property-details (property-id uint))
  (map-get? properties { property-id: property-id })
)

(define-read-only (get-bid-details (property-id uint) (bid-index uint))
  (map-get? bid-history { property-id: property-id, bid-index: bid-index })
)

(define-read-only (get-user-statistics (user principal))
  (map-get? user-stats { user: user })
)

(define-read-only (get-property-owner (property-id uint))
  (map-get? property-ownership { property-id: property-id })
)

(define-read-only (get-platform-stats)
  (ok {
    total-properties: (var-get total-properties-listed),
    total-completed: (var-get total-auctions-completed),
    total-volume: (var-get total-volume-traded),
    platform-fee: (var-get platform-fee-percent),
    is-paused: (var-get platform-paused)
  })
)

(define-read-only (is-auction-active (property-id uint))
  (is-auction-ongoing property-id)
)

(define-read-only (get-minimum-next-bid (property-id uint))
  (match (map-get? properties { property-id: property-id })
    property (
      if (> (get current-highest-bid property) u0)
        (ok (+ (get current-highest-bid property) u1000000))
        (ok (get minimum-bid property))
    )
    err-not-found
  )
)

(define-read-only (get-auction-time-remaining (property-id uint))
  (match (map-get? properties { property-id: property-id })
    property (
      if (>= stacks-block-height (get auction-end-block property))
        (ok u0)
        (ok (- (get auction-end-block property) stacks-block-height))
    )
    err-not-found
  )
)

(define-read-only (get-total-properties)
  (ok (var-get total-properties-listed))
)

(define-read-only (get-contract-balance)
  (ok (stx-get-balance (as-contract tx-sender)))
)
;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

