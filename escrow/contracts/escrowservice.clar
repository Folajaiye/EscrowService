;; Escrow Service Contract with Enhanced Security and Optimization
;; Supports multi-party escrows, dispute resolution, and automated releases

;; Constants for security and error handling
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_OWNER_ONLY (err u400))
(define-constant ERR_NOT_AUTHORIZED (err u401))
(define-constant ERR_ESCROW_NOT_FOUND (err u402))
(define-constant ERR_INSUFFICIENT_FUNDS (err u403))
(define-constant ERR_INVALID_AMOUNT (err u404))
(define-constant ERR_ESCROW_ALREADY_FUNDED (err u405))
(define-constant ERR_ESCROW_NOT_FUNDED (err u406))
(define-constant ERR_ESCROW_EXPIRED (err u407))
(define-constant ERR_ESCROW_NOT_EXPIRED (err u408))
(define-constant ERR_ALREADY_RELEASED (err u409))
(define-constant ERR_DISPUTE_ACTIVE (err u410))
(define-constant ERR_NO_DISPUTE (err u411))
(define-constant ERR_INVALID_ARBITRATOR (err u412))
(define-constant ERR_SERVICE_PAUSED (err u413))
(define-constant ERR_INVALID_MILESTONE (err u414))
(define-constant ERR_MILESTONE_NOT_APPROVED (err u415))
(define-constant ERR_INVALID_DESCRIPTION (err u416))
(define-constant ERR_INVALID_REASON (err u417))
(define-constant ERR_INVALID_EVIDENCE (err u418))

;; Escrow states for optimization
(define-constant ESCROW_STATE_CREATED u1)
(define-constant ESCROW_STATE_FUNDED u2)
(define-constant ESCROW_STATE_RELEASED u3)
(define-constant ESCROW_STATE_REFUNDED u4)
(define-constant ESCROW_STATE_DISPUTED u5)
(define-constant ESCROW_STATE_RESOLVED u6)

;; Service configuration
(define-constant MAX_ESCROW_DURATION u52560) ;; ~1 year in blocks
(define-constant MIN_ESCROW_DURATION u144) ;; ~1 day in blocks
(define-constant DEFAULT_DISPUTE_PERIOD u2016) ;; ~14 days in blocks
(define-constant SERVICE_FEE_BPS u100) ;; 1% service fee
(define-constant MIN_DESCRIPTION_LENGTH u5)
(define-constant MAX_DESCRIPTION_LENGTH u200)
(define-constant MIN_REASON_LENGTH u10)
(define-constant MIN_EVIDENCE_LENGTH u10)

;; Data variables for service state
(define-data-var service-paused bool false)
(define-data-var next-escrow-id uint u1)
(define-data-var total-escrows-created uint u0)
(define-data-var total-volume uint u0)
(define-data-var service-fee-bps uint SERVICE_FEE_BPS)
(define-data-var collected-fees uint u0)

;; Escrow data structure (optimized for gas efficiency)
(define-map escrows
  uint ;; escrow-id
  {
    buyer: principal,
    seller: principal,
    arbitrator: (optional principal),
    amount: uint,
    service-fee: uint,
    description: (string-ascii 200),
    state: uint,
    created-block: uint,
    expiry-block: uint,
    funded-block: (optional uint),
    released-block: (optional uint),
    dispute-started-block: (optional uint),
    dispute-deadline: (optional uint),
    auto-release-enabled: bool,
    milestone-based: bool
  }
)

;; Dispute information
(define-map disputes
  uint ;; escrow-id
  {
    initiated-by: principal,
    reason: (string-ascii 300),
    evidence-buyer: (optional (string-ascii 500)),
    evidence-seller: (optional (string-ascii 500)),
    arbitrator-decision: (optional uint),
    resolution-block: (optional uint)
  }
)

;; Arbitrator registry for dispute resolution
(define-map authorized-arbitrators
  principal
  {
    reputation: uint,
    cases-resolved: uint,
    success-rate: uint, ;; basis points
    fee-bps: uint,
    active: bool
  }
)

;; User statistics for reputation
(define-map user-stats
  principal
  {
    escrows-created: uint,
    escrows-completed: uint,
    disputes-initiated: uint,
    disputes-won: uint,
    reputation-score: uint
  }
)

;; Security: Check if service is paused
(define-private (is-service-paused)
  (var-get service-paused)
)

;; Security: Owner-only modifier
(define-private (is-owner)
  (is-eq tx-sender CONTRACT_OWNER)
)

;; Security: Check if arbitrator is authorized
(define-private (is-authorized-arbitrator (arbitrator principal))
  (match (map-get? authorized-arbitrators arbitrator)
    arbitrator-data (get active arbitrator-data)
    false
  )
)

;; Optimization: Calculate service fee
(define-private (calculate-service-fee (amount uint))
  (/ (* amount (var-get service-fee-bps)) u10000)
)

;; Enhanced security: Validate escrow parameters with proper bounds checking
(define-private (validate-escrow-params 
  (amount uint) 
  (expiry-block uint) 
  (description (string-ascii 200))
)
  (and
    (> amount u0)
    (<= amount u1000000000000) ;; Max 1M STX to prevent overflow
    (> expiry-block stacks-block-height)
    (<= (- expiry-block stacks-block-height) MAX_ESCROW_DURATION)
    (>= (- expiry-block stacks-block-height) MIN_ESCROW_DURATION)
    (>= (len description) MIN_DESCRIPTION_LENGTH)
    (<= (len description) MAX_DESCRIPTION_LENGTH)
  )
)

;; Enhanced validation for reason parameter
(define-private (validate-reason (reason (string-ascii 300)))
  (and
    (>= (len reason) MIN_REASON_LENGTH)
    (<= (len reason) u300)
  )
)

;; Enhanced validation for evidence parameter
(define-private (validate-evidence (evidence (string-ascii 500)))
  (and
    (>= (len evidence) MIN_EVIDENCE_LENGTH)
    (<= (len evidence) u500)
  )
)

;; Enhanced validation for arbitrator parameter
(define-private (validate-arbitrator-param (arbitrator (optional principal)))
  (match arbitrator
    arb (and 
          (not (is-eq arb tx-sender)) ;; Arbitrator cannot be the caller
          (is-authorized-arbitrator arb)) ;; Must be authorized
    true ;; None is valid
  )
)

;; Security: Check escrow authorization
(define-private (is-escrow-participant (escrow-id uint) (user principal))
  (match (map-get? escrows escrow-id)
    escrow
    (or 
      (is-eq user (get buyer escrow))
      (is-eq user (get seller escrow))
      (match (get arbitrator escrow)
        arbitrator (is-eq user arbitrator)
        false
      )
    )
    false
  )
)

;; Public function: Create escrow
(define-public (create-escrow
  (seller principal)
  (amount uint)
  (expiry-block uint)
  (description (string-ascii 200))
  (arbitrator (optional principal))
  (auto-release-enabled bool)
  (milestone-based bool)
)
  (let (
    (escrow-id (var-get next-escrow-id))
    (service-fee (calculate-service-fee amount))
    ;; Validate arbitrator parameter before use
    (validated-arbitrator (if (validate-arbitrator-param arbitrator) arbitrator none))
  )
    (begin
      ;; Security checks
      (asserts! (not (is-service-paused)) ERR_SERVICE_PAUSED)
      (asserts! (validate-escrow-params amount expiry-block description) ERR_INVALID_AMOUNT)
      (asserts! (not (is-eq tx-sender seller)) ERR_NOT_AUTHORIZED)
      (asserts! (validate-arbitrator-param arbitrator) ERR_INVALID_ARBITRATOR)
      
      ;; Create escrow with validated arbitrator
      (map-set escrows escrow-id {
        buyer: tx-sender,
        seller: seller,
        arbitrator: validated-arbitrator,
        amount: amount,
        service-fee: service-fee,
        description: description,
        state: ESCROW_STATE_CREATED,
        created-block: stacks-block-height,
        expiry-block: expiry-block,
        funded-block: none,
        released-block: none,
        dispute-started-block: none,
        dispute-deadline: none,
        auto-release-enabled: auto-release-enabled,
        milestone-based: milestone-based
      })
      
      ;; Update statistics
      (var-set next-escrow-id (+ escrow-id u1))
      (var-set total-escrows-created (+ (var-get total-escrows-created) u1))
      
      ;; Update user statistics
      (let (
        (buyer-stats (default-to {escrows-created: u0, escrows-completed: u0, disputes-initiated: u0, disputes-won: u0, reputation-score: u0} 
                                (map-get? user-stats tx-sender)))
      )
        (map-set user-stats tx-sender 
          (merge buyer-stats {escrows-created: (+ (get escrows-created buyer-stats) u1)}))
      )
      
      (print {
        action: "create-escrow",
        escrow-id: escrow-id,
        buyer: tx-sender,
        seller: seller,
        amount: amount,
        expiry-block: expiry-block
      })
      
      (ok escrow-id)
    )
  )
)

;; Public function: Fund escrow
(define-public (fund-escrow (escrow-id uint))
  (let (
    (escrow (unwrap! (map-get? escrows escrow-id) ERR_ESCROW_NOT_FOUND))
  )
    (begin
      ;; Security checks
      (asserts! (not (is-service-paused)) ERR_SERVICE_PAUSED)
      (asserts! (is-eq tx-sender (get buyer escrow)) ERR_NOT_AUTHORIZED)
      (asserts! (is-eq (get state escrow) ESCROW_STATE_CREATED) ERR_ESCROW_ALREADY_FUNDED)
      (asserts! (<= stacks-block-height (get expiry-block escrow)) ERR_ESCROW_EXPIRED)
      
      ;; Transfer funds to contract (amount + service fee)
      (let (
        (total-amount (+ (get amount escrow) (get service-fee escrow)))
      )
        (try! (stx-transfer? total-amount tx-sender (as-contract tx-sender)))
        
        ;; Update escrow state
        (map-set escrows escrow-id 
          (merge escrow {
            state: ESCROW_STATE_FUNDED,
            funded-block: (some stacks-block-height)
          }))
        
        ;; Update volume statistics
        (var-set total-volume (+ (var-get total-volume) (get amount escrow)))
        
        (print {
          action: "fund-escrow",
          escrow-id: escrow-id,
          amount: (get amount escrow),
          service-fee: (get service-fee escrow)
        })
        
        (ok true)
      )
    )
  )
)

;; Public function: Release funds (buyer or auto-release)
(define-public (release-funds (escrow-id uint))
  (let (
    (escrow (unwrap! (map-get? escrows escrow-id) ERR_ESCROW_NOT_FOUND))
  )
    (begin
      ;; Security checks
      (asserts! (not (is-service-paused)) ERR_SERVICE_PAUSED)
      (asserts! (is-eq (get state escrow) ESCROW_STATE_FUNDED) ERR_ESCROW_NOT_FUNDED)
      (asserts! (is-none (get dispute-started-block escrow)) ERR_DISPUTE_ACTIVE)
      
      ;; Authorization check (buyer or auto-release after expiry)
      (asserts! 
        (or 
          (is-eq tx-sender (get buyer escrow))
          (and 
            (get auto-release-enabled escrow)
            (> stacks-block-height (get expiry-block escrow))
          )
        ) 
        ERR_NOT_AUTHORIZED
      )
      
      ;; Release funds to seller
      (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get seller escrow))))
      
      ;; Transfer service fee to contract owner
      (try! (as-contract (stx-transfer? (get service-fee escrow) tx-sender CONTRACT_OWNER)))
      (var-set collected-fees (+ (var-get collected-fees) (get service-fee escrow)))
      
      ;; Update escrow state
      (map-set escrows escrow-id 
        (merge escrow {
          state: ESCROW_STATE_RELEASED,
          released-block: (some stacks-block-height)
        }))
      
      (print {
        action: "release-funds",
        escrow-id: escrow-id,
        released-to: (get seller escrow),
        amount: (get amount escrow)
      })
      
      (ok true)
    )
  )
)

;; Public function: Initiate dispute with enhanced validation
(define-public (initiate-dispute (escrow-id uint) (reason (string-ascii 300)))
  (let (
    (escrow (unwrap! (map-get? escrows escrow-id) ERR_ESCROW_NOT_FOUND))
  )
    (begin
      ;; Security checks
      (asserts! (not (is-service-paused)) ERR_SERVICE_PAUSED)
      (asserts! (is-eq (get state escrow) ESCROW_STATE_FUNDED) ERR_ESCROW_NOT_FUNDED)
      (asserts! (is-escrow-participant escrow-id tx-sender) ERR_NOT_AUTHORIZED)
      (asserts! (is-none (get dispute-started-block escrow)) ERR_DISPUTE_ACTIVE)
      (asserts! (validate-reason reason) ERR_INVALID_REASON)
      
      ;; Create dispute
      (map-set disputes escrow-id {
        initiated-by: tx-sender,
        reason: reason,
        evidence-buyer: none,
        evidence-seller: none,
        arbitrator-decision: none,
        resolution-block: none
      })
      
      ;; Update escrow state
      (map-set escrows escrow-id 
        (merge escrow {
          state: ESCROW_STATE_DISPUTED,
          dispute-started-block: (some stacks-block-height),
          dispute-deadline: (some (+ stacks-block-height DEFAULT_DISPUTE_PERIOD))
        }))
      
      (print {
        action: "initiate-dispute",
        escrow-id: escrow-id,
        initiated-by: tx-sender
      })
      
      (ok true)
    )
  )
)

;; Public function: Submit evidence for dispute with enhanced validation
(define-public (submit-evidence (escrow-id uint) (evidence (string-ascii 500)))
  (let (
    (escrow (unwrap! (map-get? escrows escrow-id) ERR_ESCROW_NOT_FOUND))
    (dispute (unwrap! (map-get? disputes escrow-id) ERR_NO_DISPUTE))
  )
    (begin
      ;; Security checks
      (asserts! (not (is-service-paused)) ERR_SERVICE_PAUSED)
      (asserts! (is-eq (get state escrow) ESCROW_STATE_DISPUTED) ERR_NO_DISPUTE)
      (asserts! (is-escrow-participant escrow-id tx-sender) ERR_NOT_AUTHORIZED)
      (asserts! (validate-evidence evidence) ERR_INVALID_EVIDENCE)
      
      ;; Update dispute with evidence
      (let (
        (updated-dispute
          (if (is-eq tx-sender (get buyer escrow))
            (merge dispute {evidence-buyer: (some evidence)})
            (merge dispute {evidence-seller: (some evidence)})
          )
        )
      )
        (map-set disputes escrow-id updated-dispute)
      )
      
      (print {
        action: "submit-evidence",
        escrow-id: escrow-id,
        submitted-by: tx-sender
      })
      
      (ok true)
    )
  )
)

;; Admin function: Register arbitrator with enhanced validation
(define-public (register-arbitrator 
  (arbitrator principal) 
  (fee-bps uint)
)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (asserts! (<= fee-bps u1000) ERR_INVALID_AMOUNT) ;; Max 10% fee
    (asserts! (> fee-bps u0) ERR_INVALID_AMOUNT) ;; Min fee required
    ;; Validate arbitrator principal before use
    (asserts! (not (is-eq arbitrator tx-sender)) ERR_INVALID_ARBITRATOR) ;; Owner cannot be arbitrator
    (asserts! (not (is-eq arbitrator CONTRACT_OWNER)) ERR_INVALID_ARBITRATOR) ;; Contract owner cannot be arbitrator
    
    (map-set authorized-arbitrators arbitrator {
      reputation: u100,
      cases-resolved: u0,
      success-rate: u0,
      fee-bps: fee-bps,
      active: true
    })
    
    (print {action: "register-arbitrator", arbitrator: arbitrator, fee-bps: fee-bps})
    (ok true)
  )
)

;; Admin function: Emergency pause
(define-public (pause-service)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (var-set service-paused true)
    (print {action: "pause-service"})
    (ok true)
  )
)

;; Admin function: Unpause service
(define-public (unpause-service)
  (begin
    (asserts! (is-owner) ERR_OWNER_ONLY)
    (var-set service-paused false)
    (print {action: "unpause-service"})
    (ok true)
  )
)

;; Read-only functions for querying
(define-read-only (get-escrow (escrow-id uint))
  (map-get? escrows escrow-id)
)

(define-read-only (get-dispute (escrow-id uint))
  (map-get? disputes escrow-id)
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-stats user)
)

(define-read-only (get-arbitrator-info (arbitrator principal))
  (map-get? authorized-arbitrators arbitrator)
)

(define-read-only (get-service-stats)
  {
    total-escrows: (var-get total-escrows-created),
    total-volume: (var-get total-volume),
    service-fee-bps: (var-get service-fee-bps),
    collected-fees: (var-get collected-fees),
    is-paused: (is-service-paused)
  }
)
