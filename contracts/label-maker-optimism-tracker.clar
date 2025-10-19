;; title: label-maker-optimism-tracker
;; version: 1.0
;; summary: Tracks the lifespan and effectiveness of labeled organizational containers
;; description: Monitors the inevitable decline of meticulously labeled containers as they become homes for completely unrelated items

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-CONTAINER-NOT-FOUND (err u101))
(define-constant ERR-INVALID-PARAMETERS (err u102))
(define-constant ERR-CONTAINER-ALREADY-EXISTS (err u103))
(define-constant ERR-INSUFFICIENT-BALANCE (err u104))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-LABEL-LENGTH u100)
(define-constant MIN-OPTIMISM-SCORE u1)
(define-constant MAX-OPTIMISM-SCORE u100)
(define-constant ENTROPY-MULTIPLIER u3)
(define-constant BASE-DECAY-RATE u5)

;; Data variables
(define-data-var next-container-id uint u1)
(define-data-var total-containers uint u0)
(define-data-var total-entropy-events uint u0)
(define-data-var global-optimism-decline-rate uint u15)

;; Container data structure
(define-map containers
  { container-id: uint }
  {
    owner: principal,
    label: (string-ascii 100),
    creation-block: uint,
    initial-optimism: uint,
    current-optimism: uint,
    intended-category: (string-ascii 50),
    actual-contents: (list 10 (string-ascii 30)),
    entropy-score: uint,
    last-maintenance: uint,
    decay-rate: uint,
    adherence-violations: uint
  }
)

;; Label effectiveness tracking
(define-map label-performance
  { label-hash: (buff 32) }
  {
    total-uses: uint,
    success-rate: uint,
    average-lifespan: uint,
    entropy-coefficient: uint
  }
)

;; User optimism tracking
(define-map user-optimism-history
  { user: principal }
  {
    total-containers: uint,
    average-optimism: uint,
    peak-optimism: uint,
    current-reality-index: uint,
    disillusionment-rate: uint
  }
)

;; Entropy events log
(define-map entropy-events
  { event-id: uint }
  {
    container-id: uint,
    event-type: (string-ascii 20),
    severity: uint,
    stacks-block-height: uint,
    description: (string-ascii 100)
  }
)

;; Public function: Create a new labeled container
(define-public (create-container (label (string-ascii 100)) (intended-category (string-ascii 50)) (initial-optimism uint))
  (let 
    (
      (container-id (var-get next-container-id))
      (current-block stacks-block-height)
    )
    (asserts! (and (> (len label) u0) (<= (len label) MAX-LABEL-LENGTH)) ERR-INVALID-PARAMETERS)
    (asserts! (and (>= initial-optimism MIN-OPTIMISM-SCORE) (<= initial-optimism MAX-OPTIMISM-SCORE)) ERR-INVALID-PARAMETERS)
    (asserts! (> (len intended-category) u0) ERR-INVALID-PARAMETERS)
    
    ;; Create the container record
    (map-set containers
      { container-id: container-id }
      {
        owner: tx-sender,
        label: label,
        creation-block: current-block,
        initial-optimism: initial-optimism,
        current-optimism: initial-optimism,
        intended-category: intended-category,
        actual-contents: (list),
        entropy-score: u0,
        last-maintenance: current-block,
        decay-rate: BASE-DECAY-RATE,
        adherence-violations: u0
      }
    )
    
    ;; Update tracking variables
    (var-set next-container-id (+ container-id u1))
    (var-set total-containers (+ (var-get total-containers) u1))
    
    ;; Update user optimism history
    (update-user-optimism-history tx-sender initial-optimism)
    
    (ok container-id)
  )
)

;; Public function: Add items to container (reality check)
(define-public (add-item-to-container (container-id uint) (item-description (string-ascii 30)) (matches-label bool))
  (let 
    (
      (container-data (unwrap! (map-get? containers { container-id: container-id }) ERR-CONTAINER-NOT-FOUND))
      (current-contents (get actual-contents container-data))
      (new-contents (unwrap! (as-max-len? (append current-contents item-description) u10) ERR-INVALID-PARAMETERS))
    )
    (asserts! (is-eq tx-sender (get owner container-data)) ERR-NOT-AUTHORIZED)
    
    ;; Update container with new item
    (map-set containers
      { container-id: container-id }
      (merge container-data { actual-contents: new-contents })
    )
    
    ;; Process entropy if item doesn't match label
    (if (not matches-label)
      (begin
        (process-entropy-event container-id "MISMATCH" u20 "Item doesn't match container label")
        (update-adherence-violation container-id)
      )
      true
    )
    
    (ok true)
  )
)

;; Public function: Perform maintenance on container
(define-public (perform-maintenance (container-id uint) (new-optimism uint))
  (let 
    (
      (container-data (unwrap! (map-get? containers { container-id: container-id }) ERR-CONTAINER-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get owner container-data)) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= new-optimism MIN-OPTIMISM-SCORE) (<= new-optimism MAX-OPTIMISM-SCORE)) ERR-INVALID-PARAMETERS)
    
    ;; Update container maintenance
    (map-set containers
      { container-id: container-id }
      (merge container-data {
        current-optimism: new-optimism,
        last-maintenance: stacks-block-height,
        actual-contents: (list)
      })
    )
    
    ;; Log maintenance event
    (process-entropy-event container-id "MAINTENANCE" u0 "Container reorganized and optimism renewed")
    
    (ok true)
  )
)

;; Public function: Calculate entropy degradation
(define-public (calculate-entropy-decay (container-id uint))
  (let 
    (
      (container-data (unwrap! (map-get? containers { container-id: container-id }) ERR-CONTAINER-NOT-FOUND))
      (blocks-since-maintenance (- stacks-block-height (get last-maintenance container-data)))
      (base-decay (get decay-rate container-data))
      (violation-multiplier (+ u1 (get adherence-violations container-data)))
      (entropy-increase (* (* base-decay blocks-since-maintenance) violation-multiplier))
      (new-entropy-score (+ (get entropy-score container-data) entropy-increase))
      (optimism-loss (/ entropy-increase u10))
      (new-optimism (if (>= (get current-optimism container-data) optimism-loss) 
                      (- (get current-optimism container-data) optimism-loss)
                      u1))
    )
    
    ;; Update container with decay calculations
    (map-set containers
      { container-id: container-id }
      (merge container-data {
        entropy-score: new-entropy-score,
        current-optimism: new-optimism
      })
    )
    
    ;; Log entropy event if significant
    (if (> entropy-increase u50)
      (process-entropy-event container-id "DECAY" entropy-increase "Significant entropy accumulation detected")
      true
    )
    
    (ok { entropy-score: new-entropy-score, optimism-level: new-optimism })
  )
)

;; Private function: Process entropy events
(define-private (process-entropy-event (container-id uint) (event-type (string-ascii 20)) (severity uint) (description (string-ascii 100)))
  (let 
    (
      (event-id (var-get total-entropy-events))
    )
    (map-set entropy-events
      { event-id: event-id }
      {
        container-id: container-id,
        event-type: event-type,
        severity: severity,
        stacks-block-height: stacks-block-height,
        description: description
      }
    )
    
    (var-set total-entropy-events (+ event-id u1))
    true
  )
)

;; Private function: Update adherence violations
(define-private (update-adherence-violation (container-id uint))
  (let 
    (
      (container-data (unwrap-panic (map-get? containers { container-id: container-id })))
      (new-violations (+ (get adherence-violations container-data) u1))
    )
    (map-set containers
      { container-id: container-id }
      (merge container-data { adherence-violations: new-violations })
    )
    true
  )
)

;; Private function: Update user optimism history
(define-private (update-user-optimism-history (user principal) (optimism uint))
  (let 
    (
      (current-history (default-to 
        { total-containers: u0, average-optimism: u0, peak-optimism: u0, current-reality-index: u100, disillusionment-rate: u0 }
        (map-get? user-optimism-history { user: user })))
      (new-total (+ (get total-containers current-history) u1))
      (new-peak (if (> optimism (get peak-optimism current-history)) optimism (get peak-optimism current-history)))
    )
    (map-set user-optimism-history
      { user: user }
      (merge current-history {
        total-containers: new-total,
        peak-optimism: new-peak
      })
    )
    true
  )
)

;; Read-only function: Get container information
(define-read-only (get-container-info (container-id uint))
  (map-get? containers { container-id: container-id })
)

;; Read-only function: Get user optimism history
(define-read-only (get-user-optimism (user principal))
  (map-get? user-optimism-history { user: user })
)

;; Read-only function: Calculate label effectiveness
(define-read-only (calculate-label-effectiveness (container-id uint))
  (let 
    (
      (container-data (unwrap! (map-get? containers { container-id: container-id }) (err u404)))
      (entropy-score (get entropy-score container-data))
      (violations (get adherence-violations container-data))
      (age (- stacks-block-height (get creation-block container-data)))
      (capped-entropy (if (> entropy-score u100) u100 entropy-score))
      (effectiveness-score (if (> age u0) 
                            (/ (* u100 (- u100 capped-entropy)) age)
                            u100))
    )
    (ok {
      effectiveness-percentage: effectiveness-score,
      entropy-level: entropy-score,
      violation-count: violations,
      container-age: age
    })
  )
)

;; Read-only function: Get entropy events for container
(define-read-only (get-container-entropy-events (container-id uint))
  (let 
    (
      (total-events (var-get total-entropy-events))
    )
    (ok { 
      total-events: total-events,
      container-id: container-id
    })
  )
)

;; Read-only function: Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-containers: (var-get total-containers),
    total-entropy-events: (var-get total-entropy-events),
    global-decline-rate: (var-get global-optimism-decline-rate),
    next-container-id: (var-get next-container-id)
  })
)
