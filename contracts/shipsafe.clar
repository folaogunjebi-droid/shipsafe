;; title: shipsafe
;; version: 1.0.0
;; summary: Decentralized shipping insurance with automatic payouts for late deliveries
;; description: ShipSafe allows users to create insurance policies for shipments.
;; If a shipment is delivered late, the insured party automatically receives compensation.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-already-claimed (err u105))
(define-constant err-not-delivered (err u106))
(define-constant err-not-late (err u107))
(define-constant err-policy-expired (err u108))
(define-constant err-delivery-already-updated (err u109))
(define-constant err-policy-not-active (err u110))
(define-constant err-cannot-cancel (err u111))
(define-constant err-invalid-block-height (err u112))
(define-constant err-unauthorized (err u113))

;; Policy status constants
(define-constant status-active u1)
(define-constant status-delivered-on-time u2)
(define-constant status-delivered-late u3)
(define-constant status-claimed u4)
(define-constant status-cancelled u5)

;; Data Variables
(define-data-var policy-nonce uint u0)
(define-data-var insurance-pool uint u0)
(define-data-var total-premiums-collected uint u0)
(define-data-var total-payouts-made uint u0)
(define-data-var contract-paused bool false)

;; Data Maps
(define-map policies
  { policy-id: uint }
  {
    insured: principal,
    expected-delivery-block: uint,
    premium-amount: uint,
    coverage-amount: uint,
    tracking-number: (string-ascii 64),
    status: uint,
    created-at-block: uint,
    delivered-at-block: uint,
    is-late: bool,
    payout-claimed: bool
  }
)

(define-map user-policies
  { user: principal, index: uint }
  { policy-id: uint }
)

(define-map user-policy-count
  { user: principal }
  { count: uint }
)

(define-map authorized-updaters
  { updater: principal }
  { authorized: bool }
)

;; Authorization functions
(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-authorized-updater)
  (default-to false (get authorized (map-get? authorized-updaters { updater: tx-sender })))
)

;; Public function to add authorized updaters (only owner)
(define-public (add-authorized-updater (updater principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-set authorized-updaters { updater: updater } { authorized: true }))
  )
)

;; Public function to remove authorized updaters (only owner)
(define-public (remove-authorized-updater (updater principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-set authorized-updaters { updater: updater } { authorized: false }))
  )
)

;; Pause/unpause contract (only owner)
(define-public (pause-contract)
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (var-set contract-paused true))
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (var-set contract-paused false))
  )
)

;; Create a new insurance policy
(define-public (create-policy 
    (expected-delivery-block uint) 
    (premium-amount uint) 
    (coverage-amount uint)
    (tracking-number (string-ascii 64))
  )
  (let
    (
      (policy-id (+ (var-get policy-nonce) u1))
      (user-count (default-to u0 (get count (map-get? user-policy-count { user: tx-sender }))))
    )
    (asserts! (not (var-get contract-paused)) err-policy-not-active)
    (asserts! (> premium-amount u0) err-invalid-amount)
    (asserts! (> coverage-amount u0) err-invalid-amount)
    (asserts! (> expected-delivery-block stacks-block-height) err-invalid-block-height)
    
    ;; Transfer premium from user to contract
    (try! (stx-transfer? premium-amount tx-sender (as-contract tx-sender)))
    
    ;; Update insurance pool and stats
    (var-set insurance-pool (+ (var-get insurance-pool) premium-amount))
    (var-set total-premiums-collected (+ (var-get total-premiums-collected) premium-amount))
    
    ;; Create policy
    (map-set policies
      { policy-id: policy-id }
      {
        insured: tx-sender,
        expected-delivery-block: expected-delivery-block,
        premium-amount: premium-amount,
        coverage-amount: coverage-amount,
        tracking-number: tracking-number,
        status: status-active,
        created-at-block: stacks-block-height,
        delivered-at-block: u0,
        is-late: false,
        payout-claimed: false
      }
    )
    
    ;; Track user's policies
    (map-set user-policies
      { user: tx-sender, index: user-count }
      { policy-id: policy-id }
    )
    (map-set user-policy-count
      { user: tx-sender }
      { count: (+ user-count u1) }
    )
    
    ;; Increment policy nonce
    (var-set policy-nonce policy-id)
    
    (ok policy-id)
  )
)

;; Update delivery status (can be called by authorized updaters or contract owner)
(define-public (update-delivery-status (policy-id uint) (is-late-delivery bool))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
    )
    (asserts! (or (is-contract-owner) (is-authorized-updater)) err-unauthorized)
    (asserts! (is-eq (get status policy) status-active) err-policy-not-active)
    (asserts! (is-eq (get delivered-at-block policy) u0) err-delivery-already-updated)
    
    ;; Update policy with delivery information
    (map-set policies
      { policy-id: policy-id }
      (merge policy {
        delivered-at-block: stacks-block-height,
        is-late: is-late-delivery,
        status: (if is-late-delivery status-delivered-late status-delivered-on-time)
      })
    )
    
    (ok true)
  )
)

;; Claim payout for late delivery
(define-public (claim-payout (policy-id uint))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
      (coverage (get coverage-amount policy))
    )
    (asserts! (is-eq (get insured policy) tx-sender) err-unauthorized)
    (asserts! (not (get payout-claimed policy)) err-already-claimed)
    (asserts! (> (get delivered-at-block policy) u0) err-not-delivered)
    (asserts! (get is-late policy) err-not-late)
    (asserts! (>= (var-get insurance-pool) coverage) err-insufficient-funds)
    
    ;; Transfer payout to insured
    (try! (as-contract (stx-transfer? coverage tx-sender (get insured policy))))
    
    ;; Update pool and stats
    (var-set insurance-pool (- (var-get insurance-pool) coverage))
    (var-set total-payouts-made (+ (var-get total-payouts-made) coverage))
    
    ;; Mark policy as claimed
    (map-set policies
      { policy-id: policy-id }
      (merge policy {
        payout-claimed: true,
        status: status-claimed
      })
    )
    
    (ok coverage)
  )
)

;; Cancel policy before delivery (only if not yet delivered and before expected delivery)
(define-public (cancel-policy (policy-id uint))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
      (refund-amount (/ (* (get premium-amount policy) u90) u100)) ;; 90% refund
    )
    (asserts! (is-eq (get insured policy) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status policy) status-active) err-cannot-cancel)
    (asserts! (< stacks-block-height (get expected-delivery-block policy)) err-cannot-cancel)
    (asserts! (is-eq (get delivered-at-block policy) u0) err-cannot-cancel)
    
    ;; Refund 90% of premium
    (try! (as-contract (stx-transfer? refund-amount tx-sender (get insured policy))))
    
    ;; Update pool
    (var-set insurance-pool (- (var-get insurance-pool) refund-amount))
    
    ;; Mark policy as cancelled
    (map-set policies
      { policy-id: policy-id }
      (merge policy { status: status-cancelled })
    )
    
    (ok refund-amount)
  )
)

;; Fund the insurance pool (anyone can add funds)
(define-public (fund-pool (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set insurance-pool (+ (var-get insurance-pool) amount))
    (ok true)
  )
)

;; Withdraw from pool (only owner, and only excess funds)
(define-public (withdraw-from-pool (amount uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (var-get insurance-pool) amount) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (var-set insurance-pool (- (var-get insurance-pool) amount))
    (ok true)
  )
)

;; Read-only functions

(define-read-only (get-policy (policy-id uint))
  (ok (map-get? policies { policy-id: policy-id }))
)

(define-read-only (get-pool-balance)
  (ok (var-get insurance-pool))
)

(define-read-only (get-policy-count)
  (ok (var-get policy-nonce))
)

(define-read-only (get-user-policy-count (user principal))
  (ok (default-to u0 (get count (map-get? user-policy-count { user: user }))))
)

(define-read-only (get-user-policy-at-index (user principal) (index uint))
  (ok (map-get? user-policies { user: user, index: index }))
)

(define-read-only (is-policy-active (policy-id uint))
  (match (map-get? policies { policy-id: policy-id })
    policy (ok (is-eq (get status policy) status-active))
    (ok false)
  )
)

(define-read-only (get-total-premiums-collected)
  (ok (var-get total-premiums-collected))
)

(define-read-only (get-total-payouts-made)
  (ok (var-get total-payouts-made))
)

(define-read-only (get-contract-stats)
  (ok {
    total-policies: (var-get policy-nonce),
    insurance-pool: (var-get insurance-pool),
    total-premiums: (var-get total-premiums-collected),
    total-payouts: (var-get total-payouts-made),
    is-paused: (var-get contract-paused)
  })
)

(define-read-only (is-authorized (updater principal))
  (ok (default-to false (get authorized (map-get? authorized-updaters { updater: updater }))))
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)

(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

