;; YieldStack - Decentralized Savings Vault
;; Users deposit STX, earn auto-compounded Stacking rewards
;; Shares represent proportional ownership of the vault pool

;; ============================================================
;; CONSTANTS
;; ============================================================

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-OWNER (err u100))
(define-constant ERR-ZERO-AMOUNT (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-INSUFFICIENT-SHARES (err u103))
(define-constant ERR-VAULT-EMPTY (err u104))
(define-constant ERR-PAUSED (err u105))
(define-constant ERR-ZERO-SHARES (err u106))
(define-constant PRECISION u1000000) ;; 6 decimal places

;; ============================================================
;; DATA VARS
;; ============================================================

(define-data-var total-stx-deposited uint u0)   ;; Total STX in vault
(define-data-var total-shares uint u0)           ;; Total shares issued
(define-data-var total-yield-earned uint u0)     ;; Cumulative yield added
(define-data-var is-paused bool false)           ;; Emergency pause
(define-data-var min-deposit uint u1000000)      ;; 1 STX minimum (in microSTX)

;; ============================================================
;; DATA MAPS
;; ============================================================

(define-map user-shares
  { user: principal }
  { shares: uint }
)

(define-map user-deposited
  { user: principal }
  { amount: uint }
)

;; ============================================================
;; PRIVATE FUNCTIONS
;; ============================================================

(define-private (calculate-shares-to-mint (stx-amount uint))
  (let (
    (current-total-stx (var-get total-stx-deposited))
    (current-total-shares (var-get total-shares))
  )
    (if (is-eq current-total-shares u0)
      stx-amount
      (/ (* stx-amount current-total-shares) current-total-stx)
    )
  )
)

(define-private (calculate-stx-for-shares (share-amount uint))
  (let (
    (current-total-stx (var-get total-stx-deposited))
    (current-total-shares (var-get total-shares))
  )
    (if (is-eq current-total-shares u0)
      u0
      (/ (* share-amount current-total-stx) current-total-shares)
    )
  )
)

(define-private (get-user-shares-balance (user principal))
  (default-to u0 (get shares (map-get? user-shares { user: user })))
)

;; ============================================================
;; PUBLIC FUNCTIONS
;; ============================================================

(define-public (deposit (stx-amount uint))
  (let (
    (caller tx-sender)
    (shares-to-mint (calculate-shares-to-mint stx-amount))
    (current-user-shares (get-user-shares-balance caller))
    (current-deposited (default-to u0 (get amount (map-get? user-deposited { user: caller }))))
  )
    (asserts! (not (var-get is-paused)) ERR-PAUSED)
    (asserts! (>= stx-amount (var-get min-deposit)) ERR-ZERO-AMOUNT)
    (asserts! (> shares-to-mint u0) ERR-ZERO-SHARES)

    (try! (stx-transfer? stx-amount caller (as-contract tx-sender)))

    (map-set user-shares
      { user: caller }
      { shares: (+ current-user-shares shares-to-mint) }
    )
    (map-set user-deposited
      { user: caller }
      { amount: (+ current-deposited stx-amount) }
    )

    (var-set total-stx-deposited (+ (var-get total-stx-deposited) stx-amount))
    (var-set total-shares (+ (var-get total-shares) shares-to-mint))

    (ok shares-to-mint)
  )
)

(define-public (withdraw (share-amount uint))
  (let (
    (caller tx-sender)
    (current-user-shares (get-user-shares-balance caller))
    (stx-to-return (calculate-stx-for-shares share-amount))
  )
    (asserts! (not (var-get is-paused)) ERR-PAUSED)
    (asserts! (> share-amount u0) ERR-ZERO-AMOUNT)
    (asserts! (>= current-user-shares share-amount) ERR-INSUFFICIENT-SHARES)
    (asserts! (> stx-to-return u0) ERR-VAULT-EMPTY)

    (map-set user-shares
      { user: caller }
      { shares: (- current-user-shares share-amount) }
    )

    (var-set total-shares (- (var-get total-shares) share-amount))
    (var-set total-stx-deposited (- (var-get total-stx-deposited) stx-to-return))

    (try! (as-contract (stx-transfer? stx-to-return tx-sender caller)))

    (ok stx-to-return)
  )
)

(define-public (withdraw-all)
  (let (
    (caller tx-sender)
    (user-shares-balance (get-user-shares-balance caller))
  )
    (asserts! (> user-shares-balance u0) ERR-INSUFFICIENT-SHARES)
    (withdraw user-shares-balance)
  )
)

;; ============================================================
;; OWNER / YIELD MANAGEMENT
;; ============================================================

(define-public (add-yield (stx-amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-OWNER)
    (asserts! (> stx-amount u0) ERR-ZERO-AMOUNT)
    (asserts! (> (var-get total-shares) u0) ERR-VAULT-EMPTY)

    (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))

    (var-set total-stx-deposited (+ (var-get total-stx-deposited) stx-amount))
    (var-set total-yield-earned (+ (var-get total-yield-earned) stx-amount))

    (ok stx-amount)
  )
)

(define-public (set-min-deposit (new-min uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-OWNER)
    (asserts! (> new-min u0) ERR-ZERO-AMOUNT)
    (var-set min-deposit new-min)
    (ok new-min)
  )
)

(define-public (set-paused (paused bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-OWNER)
    (var-set is-paused paused)
    (ok paused)
  )
)

;; ============================================================
;; READ-ONLY FUNCTIONS
;; ============================================================

(define-read-only (get-vault-info)
  (ok {
    total-stx: (var-get total-stx-deposited),
    total-shares: (var-get total-shares),
    total-yield: (var-get total-yield-earned),
    is-paused: (var-get is-paused),
    min-deposit: (var-get min-deposit),
    share-price: (get-share-price)
  })
)

(define-read-only (get-share-price)
  (let (
    (total-stx (var-get total-stx-deposited))
    (total-sh (var-get total-shares))
  )
    (if (is-eq total-sh u0)
      PRECISION
      (/ (* total-stx PRECISION) total-sh)
    )
  )
)

(define-read-only (get-user-shares (user principal))
  (ok (get-user-shares-balance user))
)

(define-read-only (get-user-stx-value (user principal))
  (let (
    (user-share-balance (get-user-shares-balance user))
  )
    (ok (calculate-stx-for-shares user-share-balance))
  )
)

(define-read-only (get-user-deposited (user principal))
  (ok (default-to u0 (get amount (map-get? user-deposited { user: user }))))
)

(define-read-only (get-user-yield (user principal))
  (let (
    (stx-value (unwrap-panic (get-user-stx-value user)))
    (deposited (default-to u0 (get amount (map-get? user-deposited { user: user }))))
  )
    (ok (if (> stx-value deposited)
      (- stx-value deposited)
      u0
    ))
  )
)

(define-read-only (preview-deposit (stx-amount uint))
  (ok (calculate-shares-to-mint stx-amount))
)

(define-read-only (preview-withdraw (share-amount uint))
  (ok (calculate-stx-for-shares share-amount))
)