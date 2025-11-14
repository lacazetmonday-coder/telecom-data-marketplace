;; Telecom Data Sharing Marketplace Contract
;; Enables users to list, buy, and sell unused mobile data packages on-chain

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-invalid-price (err u106))
(define-constant err-listing-expired (err u107))
(define-constant err-listing-not-active (err u108))
(define-constant err-cannot-buy-own-listing (err u109))
(define-constant err-invalid-expiration (err u110))
(define-constant err-transfer-failed (err u111))

;; Data Variables
(define-data-var listing-nonce uint u0)
(define-data-var total-marketplace-volume uint u0)
(define-data-var total-transactions uint u0)
(define-data-var platform-fee-percentage uint u2) ;; 2% platform fee
(define-data-var platform-fee-collected uint u0)

;; Data Maps

;; Listing structure: stores all data package listings
(define-map listings
  { listing-id: uint }
  {
    seller: principal,
    data-amount-mb: uint,
    price-stx: uint,
    expiration-block: uint,
    active: bool,
    created-at-block: uint
  }
)

;; User data inventory: tracks purchased data per user
(define-map user-data-balance
  { user: principal }
  { total-data-mb: uint }
)

;; User statistics: tracks buying and selling activity
(define-map user-stats
  { user: principal }
  {
    total-sold-mb: uint,
    total-purchased-mb: uint,
    total-earnings-stx: uint,
    total-spent-stx: uint,
    listings-created: uint,
    purchases-made: uint
  }
)

;; Transaction history: records each completed transaction
(define-map transaction-history
  { tx-id: uint }
  {
    listing-id: uint,
    seller: principal,
    buyer: principal,
    data-amount-mb: uint,
    price-stx: uint,
    platform-fee: uint,
    completed-at-block: uint
  }
)

;; User listings index: tracks all listings created by a user
(define-map user-listings
  { user: principal, index: uint }
  { listing-id: uint }
)

(define-map user-listing-count
  { user: principal }
  { count: uint }
)

;; Private Functions

;; Calculate platform fee from price
(define-private (calculate-platform-fee (price uint))
  (/ (* price (var-get platform-fee-percentage)) u100)
)

;; Get seller payout after platform fee
(define-private (calculate-seller-payout (price uint))
  (- price (calculate-platform-fee price))
)

;; Check if listing has expired
(define-private (is-listing-expired (expiration-block uint))
  (>= stacks-block-height expiration-block)
)

;; Initialize user stats if not exists
(define-private (init-user-stats (user principal))
  (match (map-get? user-stats { user: user })
    stats true
    (begin
      (map-set user-stats
        { user: user }
        {
          total-sold-mb: u0,
          total-purchased-mb: u0,
          total-earnings-stx: u0,
          total-spent-stx: u0,
          listings-created: u0,
          purchases-made: u0
        }
      )
      true
    )
  )
)

;; Initialize user data balance if not exists
(define-private (init-user-balance (user principal))
  (match (map-get? user-data-balance { user: user })
    balance true
    (begin
      (map-set user-data-balance
        { user: user }
        { total-data-mb: u0 }
      )
      true
    )
  )
)

;; Update user stats after sale
(define-private (update-seller-stats (seller principal) (data-amount uint) (earnings uint))
  (let
    (
      (stats (unwrap-panic (map-get? user-stats { user: seller })))
    )
    (map-set user-stats
      { user: seller }
      {
        total-sold-mb: (+ (get total-sold-mb stats) data-amount),
        total-purchased-mb: (get total-purchased-mb stats),
        total-earnings-stx: (+ (get total-earnings-stx stats) earnings),
        total-spent-stx: (get total-spent-stx stats),
        listings-created: (get listings-created stats),
        purchases-made: (get purchases-made stats)
      }
    )
  )
)

;; Update user stats after purchase
(define-private (update-buyer-stats (buyer principal) (data-amount uint) (spent uint))
  (let
    (
      (stats (unwrap-panic (map-get? user-stats { user: buyer })))
    )
    (map-set user-stats
      { user: buyer }
      {
        total-sold-mb: (get total-sold-mb stats),
        total-purchased-mb: (+ (get total-purchased-mb stats) data-amount),
        total-earnings-stx: (get total-earnings-stx stats),
        total-spent-stx: (+ (get total-spent-stx stats) spent),
        listings-created: (get listings-created stats),
        purchases-made: (+ (get purchases-made stats) u1)
      }
    )
  )
)

;; Public Functions

;; Create a new data package listing
(define-public (create-listing (data-amount-mb uint) (price-stx uint) (duration-blocks uint))
  (let
    (
      (listing-id (+ (var-get listing-nonce) u1))
      (expiration-block (+ stacks-block-height duration-blocks))
      (seller tx-sender)
    )
    ;; Validate inputs
    (asserts! (> data-amount-mb u0) err-invalid-amount)
    (asserts! (> price-stx u0) err-invalid-price)
    (asserts! (> duration-blocks u0) err-invalid-expiration)
    
    ;; Initialize user stats if needed
    (init-user-stats seller)
    
    ;; Create the listing
    (map-set listings
      { listing-id: listing-id }
      {
        seller: seller,
        data-amount-mb: data-amount-mb,
        price-stx: price-stx,
        expiration-block: expiration-block,
        active: true,
        created-at-block: stacks-block-height
      }
    )
    
    ;; Update user's listing index
    (let
      (
        (current-count (default-to { count: u0 } (map-get? user-listing-count { user: seller })))
        (new-count (+ (get count current-count) u1))
      )
      (map-set user-listings
        { user: seller, index: new-count }
        { listing-id: listing-id }
      )
      (map-set user-listing-count
        { user: seller }
        { count: new-count }
      )
    )
    
    ;; Update user stats
    (let
      (
        (stats (unwrap-panic (map-get? user-stats { user: seller })))
      )
      (map-set user-stats
        { user: seller }
        (merge stats { listings-created: (+ (get listings-created stats) u1) })
      )
    )
    
    ;; Increment listing nonce
    (var-set listing-nonce listing-id)
    
    (ok listing-id)
  )
)

;; Purchase a data package listing
(define-public (purchase-listing (listing-id uint))
  (let
    (
      (listing (unwrap! (map-get? listings { listing-id: listing-id }) err-not-found))
      (buyer tx-sender)
      (seller (get seller listing))
      (price (get price-stx listing))
      (data-amount (get data-amount-mb listing))
      (platform-fee (calculate-platform-fee price))
      (seller-payout (calculate-seller-payout price))
    )
    ;; Validate purchase
    (asserts! (get active listing) err-listing-not-active)
    (asserts! (not (is-listing-expired (get expiration-block listing))) err-listing-expired)
    (asserts! (not (is-eq buyer seller)) err-cannot-buy-own-listing)
    
    ;; Initialize buyer stats and balance if needed
    (init-user-stats buyer)
    (init-user-balance buyer)
    
    ;; Transfer STX from buyer to seller
    (match (stx-transfer? seller-payout buyer seller)
      success-seller
        ;; Transfer platform fee to contract
        (match (stx-transfer? platform-fee buyer contract-owner)
          success-fee
            (begin
              ;; Update listing to inactive
              (map-set listings
                { listing-id: listing-id }
                (merge listing { active: false })
              )
              
              ;; Update buyer's data balance
              (let
                (
                  (buyer-balance (default-to { total-data-mb: u0 } (map-get? user-data-balance { user: buyer })))
                )
                (map-set user-data-balance
                  { user: buyer }
                  { total-data-mb: (+ (get total-data-mb buyer-balance) data-amount) }
                )
              )
              
              ;; Update seller stats
              (update-seller-stats seller data-amount seller-payout)
              
              ;; Update buyer stats
              (update-buyer-stats buyer data-amount price)
              
              ;; Record transaction
              (let
                (
                  (tx-id (+ (var-get total-transactions) u1))
                )
                (map-set transaction-history
                  { tx-id: tx-id }
                  {
                    listing-id: listing-id,
                    seller: seller,
                    buyer: buyer,
                    data-amount-mb: data-amount,
                    price-stx: price,
                    platform-fee: platform-fee,
                    completed-at-block: stacks-block-height
                  }
                )
                (var-set total-transactions tx-id)
              )
              
              ;; Update marketplace stats
              (var-set total-marketplace-volume (+ (var-get total-marketplace-volume) price))
              (var-set platform-fee-collected (+ (var-get platform-fee-collected) platform-fee))
              
              (ok true)
            )
          error-fee err-transfer-failed
        )
      error-seller err-transfer-failed
    )
  )
)

;; Withdraw a listing (only by seller)
(define-public (withdraw-listing (listing-id uint))
  (let
    (
      (listing (unwrap! (map-get? listings { listing-id: listing-id }) err-not-found))
      (caller tx-sender)
    )
    ;; Validate withdrawal
    (asserts! (is-eq caller (get seller listing)) err-unauthorized)
    (asserts! (get active listing) err-listing-not-active)
    
    ;; Deactivate listing
    (map-set listings
      { listing-id: listing-id }
      (merge listing { active: false })
    )
    
    (ok true)
  )
)

;; Update listing price (only by seller, only if still active)
(define-public (update-listing-price (listing-id uint) (new-price-stx uint))
  (let
    (
      (listing (unwrap! (map-get? listings { listing-id: listing-id }) err-not-found))
      (caller tx-sender)
    )
    ;; Validate update
    (asserts! (is-eq caller (get seller listing)) err-unauthorized)
    (asserts! (get active listing) err-listing-not-active)
    (asserts! (> new-price-stx u0) err-invalid-price)
    (asserts! (not (is-listing-expired (get expiration-block listing))) err-listing-expired)
    
    ;; Update price
    (map-set listings
      { listing-id: listing-id }
      (merge listing { price-stx: new-price-stx })
    )
    
    (ok true)
  )
)

;; Extend listing expiration (only by seller)
(define-public (extend-listing (listing-id uint) (additional-blocks uint))
  (let
    (
      (listing (unwrap! (map-get? listings { listing-id: listing-id }) err-not-found))
      (caller tx-sender)
    )
    ;; Validate extension
    (asserts! (is-eq caller (get seller listing)) err-unauthorized)
    (asserts! (get active listing) err-listing-not-active)
    (asserts! (> additional-blocks u0) err-invalid-expiration)
    
    ;; Extend expiration
    (map-set listings
      { listing-id: listing-id }
      (merge listing { expiration-block: (+ (get expiration-block listing) additional-blocks) })
    )
    
    (ok true)
  )
)

;; Use data from user's balance
(define-public (use-data (amount-mb uint))
  (let
    (
      (user tx-sender)
      (balance (unwrap! (map-get? user-data-balance { user: user }) err-not-found))
      (current-balance (get total-data-mb balance))
    )
    ;; Validate usage
    (asserts! (>= current-balance amount-mb) err-insufficient-funds)
    (asserts! (> amount-mb u0) err-invalid-amount)
    
    ;; Deduct data from balance
    (map-set user-data-balance
      { user: user }
      { total-data-mb: (- current-balance amount-mb) }
    )
    
    (ok true)
  )
)

;; Admin function: update platform fee (only contract owner)
(define-public (set-platform-fee (new-fee-percentage uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee-percentage u10) err-invalid-amount) ;; Max 10% fee
    (var-set platform-fee-percentage new-fee-percentage)
    (ok true)
  )
)

;; Read-only Functions

;; Get listing details
(define-read-only (get-listing (listing-id uint))
  (map-get? listings { listing-id: listing-id })
)

;; Get user data balance
(define-read-only (get-user-balance (user principal))
  (default-to { total-data-mb: u0 } (map-get? user-data-balance { user: user }))
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (map-get? user-stats { user: user })
)

;; Get transaction details
(define-read-only (get-transaction (tx-id uint))
  (map-get? transaction-history { tx-id: tx-id })
)

;; Get marketplace statistics
(define-read-only (get-marketplace-stats)
  {
    total-volume: (var-get total-marketplace-volume),
    total-transactions: (var-get total-transactions),
    total-listings: (var-get listing-nonce),
    platform-fee-percentage: (var-get platform-fee-percentage),
    platform-fee-collected: (var-get platform-fee-collected)
  }
)

;; Get current platform fee percentage
(define-read-only (get-platform-fee-percentage)
  (var-get platform-fee-percentage)
)

;; Check if listing is active and valid
(define-read-only (is-listing-available (listing-id uint))
  (match (map-get? listings { listing-id: listing-id })
    listing
      (and
        (get active listing)
        (not (is-listing-expired (get expiration-block listing)))
      )
    false
  )
)

;; Get user's listing by index
(define-read-only (get-user-listing-at-index (user principal) (index uint))
  (map-get? user-listings { user: user, index: index })
)

;; Get user's total listing count
(define-read-only (get-user-listing-count (user principal))
  (default-to { count: u0 } (map-get? user-listing-count { user: user }))
)

;; Calculate what buyer would pay and seller would receive
(define-read-only (calculate-transaction-amounts (price uint))
  {
    total-price: price,
    platform-fee: (calculate-platform-fee price),
    seller-receives: (calculate-seller-payout price)
  }
)

;; Get listing price with fee breakdown
(define-read-only (get-listing-price-breakdown (listing-id uint))
  (match (map-get? listings { listing-id: listing-id })
    listing
      (let
        (
          (price (get price-stx listing))
        )
        (ok {
          listing-price: price,
          platform-fee: (calculate-platform-fee price),
          seller-receives: (calculate-seller-payout price)
        })
      )
    err-not-found
  )
)

;; title: data-marketplace
;; version:
;; summary:
;; description:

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

