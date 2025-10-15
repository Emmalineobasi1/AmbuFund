;; Village Ambulance Fund Smart Contract
;; Community-driven collective ownership system for emergency vehicles

;; Error constants
(define-constant ERR-NOT-AUTHORIZED u1)
(define-constant ERR-INSUFFICIENT-FUNDS u2)
(define-constant ERR-INVALID-AMOUNT u3)
(define-constant ERR-PROPOSAL-NOT-FOUND u4)
(define-constant ERR-ALREADY-VOTED u5)
(define-constant ERR-VOTING-ENDED u6)
(define-constant ERR-PROPOSAL-NOT-APPROVED u7)
(define-constant ERR-VEHICLE-EXISTS u8)
(define-constant ERR-VEHICLE-NOT-FOUND u9)
(define-constant ERR-INSUFFICIENT-OWNERSHIP u10)
(define-constant ERR-WITHDRAWAL-NOT-ALLOWED u11)
(define-constant ERR-INVALID-PROPOSAL u12)

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-CONTRIBUTION u100000) ;; Minimum 0.1 STX contribution
(define-constant MIN-OWNERSHIP-FOR-PROPOSAL u5000) ;; 5% ownership required to propose
(define-constant VOTING-PERIOD u1008) ;; ~7 days in blocks
(define-constant APPROVAL-THRESHOLD u6000) ;; 60% approval required
(define-constant EMERGENCY-FUND-PERCENTAGE u2000) ;; 20% reserved for emergencies
(define-constant BASIS-POINTS u10000)
(define-constant MAX-CONTRIBUTION u100000000) ;; 100 STX max per contribution

;; Data variables
(define-data-var total-fund-balance uint u0)
(define-data-var total-contributors uint u0)
(define-data-var next-proposal-id uint u1)
(define-data-var next-vehicle-id uint u1)
(define-data-var emergency-fund-balance uint u0)
(define-data-var fund-manager principal CONTRACT-OWNER)
(define-data-var fund-active bool true)

;; Community contributor registry
(define-map contributors
  principal
  {
    total-contributed: uint,
    ownership-percentage: uint,
    voting-power: uint,
    last-contribution: uint,
    contribution-count: uint,
    member-since: uint,
    can-withdraw: bool
  }
)

;; Vehicle registry
(define-map vehicles
  (string-ascii 32) ;; vehicle-id
  {
    purchase-cost: uint,
    purchase-date: uint,
    current-status: (string-ascii 32),
    total-usage-hours: uint,
    last-maintenance: uint,
    next-maintenance-due: uint,
    depreciation-value: uint,
    active: bool
  }
)

;; Purchase proposals
(define-map purchase-proposals
  uint ;; proposal-id
  {
    proposer: principal,
    vehicle-id: (string-ascii 32),
    cost: uint,
    description: (string-ascii 256),
    proposal-date: uint,
    voting-deadline: uint,
    votes-for: uint,
    votes-against: uint,
    total-voting-power: uint,
    approved: bool,
    executed: bool,
    emergency: bool
  }
)

;; Voting records
(define-map votes
  { proposal-id: uint, voter: principal }
  {
    vote: bool, ;; true = for, false = against
    voting-power: uint,
    vote-date: uint
  }
)

;; Contribution history
(define-map contribution-history
  { contributor: principal, contribution-index: uint }
  {
    amount: uint,
    date: uint,
    fund-balance-after: uint
  }
)

;; Contribution count per user
(define-map contribution-count
  principal
  uint
)

;; Withdrawal requests
(define-map withdrawal-requests
  principal
  {
    amount: uint,
    request-date: uint,
    approved: bool,
    processed: bool,
    reason: (string-ascii 256)
  }
)

;; Authorization helpers
(define-private (is-fund-manager)
  (is-eq tx-sender (var-get fund-manager))
)

(define-private (is-fund-active)
  (var-get fund-active)
)

;; Input validation
(define-private (is-valid-contribution (amount uint))
  (and (>= amount MIN-CONTRIBUTION) (<= amount MAX-CONTRIBUTION))
)

(define-private (is-valid-vehicle-id (vehicle-id (string-ascii 32)))
  (> (len vehicle-id) u0)
)

;; Get contributor info or default
(define-private (get-contributor-or-default (contributor principal))
  (default-to
    {
      total-contributed: u0,
      ownership-percentage: u0,
      voting-power: u0,
      last-contribution: u0,
      contribution-count: u0,
      member-since: u0,
      can-withdraw: true
    }
    (map-get? contributors contributor)
  )
)

;; Calculate ownership percentage
(define-private (calculate-ownership (contributor-amount uint) (total-fund uint))
  (if (is-eq total-fund u0)
    u0
    (/ (* contributor-amount BASIS-POINTS) total-fund)
  )
)

;; Update all ownership percentages
(define-private (recalculate-ownership (new-contributor principal) (new-amount uint))
  (let 
    (
      (old-total (var-get total-fund-balance))
      (new-total (+ old-total new-amount))
    )
    ;; Update the new contributor's ownership
    (let ((contributor-info (get-contributor-or-default new-contributor)))
      (map-set contributors new-contributor
        (merge contributor-info
          {
            ownership-percentage: (calculate-ownership 
              (+ (get total-contributed contributor-info) new-amount)
              new-total
            ),
            voting-power: (+ (get total-contributed contributor-info) new-amount)
          }
        )
      )
    )
  )
)

;; Add to contribution history
(define-private (add-contribution-history (contributor principal) (amount uint))
  (let 
    (
      (count (default-to u0 (map-get? contribution-count contributor)))
    )
    (map-set contribution-count contributor (+ count u1))
    (map-set contribution-history
      { contributor: contributor, contribution-index: count }
      {
        amount: amount,
        date: stacks-block-height,
        fund-balance-after: (var-get total-fund-balance)
      }
    )
  )
)

;; Check if user has enough ownership to propose
(define-private (has-proposal-rights (user principal))
  (let ((contributor-info (get-contributor-or-default user)))
    (>= (get ownership-percentage contributor-info) MIN-OWNERSHIP-FOR-PROPOSAL)
  )
)

;; PUBLIC FUNCTIONS

;; Contribute to the ambulance fund
(define-public (contribute-to-fund (amount uint))
  (let 
    (
      (contributor tx-sender)
      (current-balance (var-get total-fund-balance))
      (contributor-info (get-contributor-or-default contributor))
      (emergency-allocation (/ (* amount EMERGENCY-FUND-PERCENTAGE) BASIS-POINTS))
      (regular-allocation (- amount emergency-allocation))
    )
    ;; Validate fund is active
    (asserts! (is-fund-active) (err ERR-NOT-AUTHORIZED))
    
    ;; Validate contribution amount
    (asserts! (is-valid-contribution amount) (err ERR-INVALID-AMOUNT))
    
    ;; Check contributor has sufficient STX
    (asserts! (>= (stx-get-balance contributor) amount) (err ERR-INSUFFICIENT-FUNDS))
    
    ;; Transfer STX to contract
    (unwrap! (stx-transfer? amount contributor (as-contract tx-sender)) (err ERR-INSUFFICIENT-FUNDS))
    
    ;; Update fund balances
    (var-set total-fund-balance (+ current-balance regular-allocation))
    (var-set emergency-fund-balance (+ (var-get emergency-fund-balance) emergency-allocation))
    
    ;; Update contributor info
    (if (is-eq (get total-contributed contributor-info) u0)
      (var-set total-contributors (+ (var-get total-contributors) u1))
      true
    )
    
    (map-set contributors contributor
      {
        total-contributed: (+ (get total-contributed contributor-info) amount),
        ownership-percentage: u0, ;; Will be updated by recalculate-ownership
        voting-power: (+ (get voting-power contributor-info) amount),
        last-contribution: stacks-block-height,
        contribution-count: (+ (get contribution-count contributor-info) u1),
        member-since: (if (is-eq (get member-since contributor-info) u0) 
                        stacks-block-height 
                        (get member-since contributor-info)),
        can-withdraw: true
      }
    )
    
    ;; Recalculate ownership percentages
    (recalculate-ownership contributor regular-allocation)
    
    ;; Add to contribution history
    (add-contribution-history contributor amount)
    
    (ok {
      amount-contributed: amount,
      new-total-fund: (var-get total-fund-balance),
      ownership-percentage: (get ownership-percentage (unwrap-panic (map-get? contributors contributor)))
    })
  )
)

;; Propose vehicle purchase
(define-public (propose-vehicle-purchase 
  (vehicle-id (string-ascii 32))
  (cost uint)
  (description (string-ascii 256))
  (is-emergency bool)
  )
  (let 
    (
      (proposal-id (var-get next-proposal-id))
      (proposer tx-sender)
    )
    ;; Validate fund is active
    (asserts! (is-fund-active) (err ERR-NOT-AUTHORIZED))
    
    ;; Validate proposal rights (unless emergency)
    (asserts! (or is-emergency (has-proposal-rights proposer)) (err ERR-INSUFFICIENT-OWNERSHIP))
    
    ;; Validate inputs
    (asserts! (is-valid-vehicle-id vehicle-id) (err ERR-INVALID-PROPOSAL))
    (asserts! (> cost u0) (err ERR-INVALID-AMOUNT))
    
    ;; Check vehicle doesn't already exist
    (asserts! (is-none (map-get? vehicles vehicle-id)) (err ERR-VEHICLE-EXISTS))
    
    ;; Check sufficient funds
    (if is-emergency
      (asserts! (<= cost (var-get emergency-fund-balance)) (err ERR-INSUFFICIENT-FUNDS))
      (asserts! (<= cost (var-get total-fund-balance)) (err ERR-INSUFFICIENT-FUNDS))
    )
    
    ;; Create proposal
    (map-set purchase-proposals proposal-id
      {
        proposer: proposer,
        vehicle-id: vehicle-id,
        cost: cost,
        description: description,
        proposal-date: stacks-block-height,
        voting-deadline: (+ stacks-block-height VOTING-PERIOD),
        votes-for: u0,
        votes-against: u0,
        total-voting-power: u0,
        approved: false,
        executed: false,
        emergency: is-emergency
      }
    )
    
    ;; Update proposal counter
    (var-set next-proposal-id (+ proposal-id u1))
    
    (ok {
      proposal-id: proposal-id,
      proposer: proposer,
      vehicle-id: vehicle-id,
      voting-deadline: (+ stacks-block-height VOTING-PERIOD)
    })
  )
)

;; Vote on proposal
(define-public (vote-on-proposal (proposal-id uint) (support bool))
  (let 
    (
      (voter tx-sender)
      (proposal (unwrap! (map-get? purchase-proposals proposal-id) (err ERR-PROPOSAL-NOT-FOUND)))
      (contributor-info (unwrap! (map-get? contributors voter) (err ERR-NOT-AUTHORIZED)))
      (voting-power (get voting-power contributor-info))
    )
    ;; Check voting is still open
    (asserts! (<= stacks-block-height (get voting-deadline proposal)) (err ERR-VOTING-ENDED))
    
    ;; Check voter hasn't already voted
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: voter })) (err ERR-ALREADY-VOTED))
    
    ;; Record vote
    (map-set votes
      { proposal-id: proposal-id, voter: voter }
      {
        vote: support,
        voting-power: voting-power,
        vote-date: stacks-block-height
      }
    )
    
    ;; Update proposal vote counts
    (map-set purchase-proposals proposal-id
      (merge proposal
        {
          votes-for: (if support 
                       (+ (get votes-for proposal) voting-power)
                       (get votes-for proposal)),
          votes-against: (if support
                           (get votes-against proposal)
                           (+ (get votes-against proposal) voting-power)),
          total-voting-power: (+ (get total-voting-power proposal) voting-power)
        }
      )
    )
    
    (ok {
      voter: voter,
      proposal-id: proposal-id,
      vote: support,
      voting-power: voting-power
    })
  )
)

;; Execute approved vehicle purchase
(define-public (purchase-vehicle (proposal-id uint))
  (let 
    (
      (proposal (unwrap! (map-get? purchase-proposals proposal-id) (err ERR-PROPOSAL-NOT-FOUND)))
      (cost (get cost proposal))
      (vehicle-id (get vehicle-id proposal))
      (is-emergency (get emergency proposal))
    )
    ;; Check voting has ended
    (asserts! (> stacks-block-height (get voting-deadline proposal)) (err ERR-VOTING-ENDED))
    
    ;; Check proposal hasn't been executed
    (asserts! (not (get executed proposal)) (err ERR-PROPOSAL-NOT-APPROVED))
    
    ;; Check approval threshold met (or emergency)
    (let 
      (
        (approval-percentage (if (> (get total-voting-power proposal) u0)
                               (/ (* (get votes-for proposal) BASIS-POINTS) (get total-voting-power proposal))
                               u0))
      )
      (asserts! (or is-emergency (>= approval-percentage APPROVAL-THRESHOLD)) (err ERR-PROPOSAL-NOT-APPROVED))
    )
    
    ;; Deduct cost from appropriate fund
    (if is-emergency
      (var-set emergency-fund-balance (- (var-get emergency-fund-balance) cost))
      (var-set total-fund-balance (- (var-get total-fund-balance) cost))
    )
    
    ;; Create vehicle record
    (map-set vehicles vehicle-id
      {
        purchase-cost: cost,
        purchase-date: stacks-block-height,
        current-status: "operational",
        total-usage-hours: u0,
        last-maintenance: stacks-block-height,
        next-maintenance-due: (+ stacks-block-height u4320), ;; ~30 days
        depreciation-value: cost,
        active: true
      }
    )
    
    ;; Mark proposal as executed
    (map-set purchase-proposals proposal-id
      (merge proposal { executed: true, approved: true })
    )
    
    ;; Update vehicle counter
    (var-set next-vehicle-id (+ (var-get next-vehicle-id) u1))
    
    (ok {
      vehicle-id: vehicle-id,
      cost: cost,
      purchase-date: stacks-block-height
    })
  )
)

;; Request contribution withdrawal
(define-public (request-withdrawal (amount uint) (reason (string-ascii 256)))
  (let 
    (
      (requester tx-sender)
      (contributor-info (unwrap! (map-get? contributors requester) (err ERR-NOT-AUTHORIZED)))
    )
    ;; Check withdrawal is allowed
    (asserts! (get can-withdraw contributor-info) (err ERR-WITHDRAWAL-NOT-ALLOWED))
    
    ;; Check sufficient contribution
    (asserts! (<= amount (get total-contributed contributor-info)) (err ERR-INVALID-AMOUNT))
    
    ;; Create withdrawal request
    (map-set withdrawal-requests requester
      {
        amount: amount,
        request-date: stacks-block-height,
        approved: false,
        processed: false,
        reason: reason
      }
    )
    
    (ok {
      requester: requester,
      amount: amount,
      request-date: stacks-block-height
    })
  )
)

;; Emergency fund release (fund manager only)
(define-public (emergency-fund-release (amount uint) (recipient principal))
  (begin
    ;; Only fund manager can release emergency funds
    (asserts! (is-fund-manager) (err ERR-NOT-AUTHORIZED))
    
    ;; Check sufficient emergency funds
    (asserts! (<= amount (var-get emergency-fund-balance)) (err ERR-INSUFFICIENT-FUNDS))
    
    ;; Transfer emergency funds
    (unwrap! (as-contract (stx-transfer? amount tx-sender recipient)) (err ERR-INSUFFICIENT-FUNDS))
    
    ;; Update emergency fund balance
    (var-set emergency-fund-balance (- (var-get emergency-fund-balance) amount))
    
    (ok {
      amount: amount,
      recipient: recipient,
      remaining-emergency-funds: (var-get emergency-fund-balance)
    })
  )
)

;; Set fund active status (fund manager only)
(define-public (set-fund-active (active bool))
  (begin
    (asserts! (is-fund-manager) (err ERR-NOT-AUTHORIZED))
    (var-set fund-active active)
    (ok true)
  )
)

;; READ-ONLY FUNCTIONS

;; Get contributor information
(define-read-only (get-contributor-info (contributor principal))
  (map-get? contributors contributor)
)

;; Get fund balance
(define-read-only (get-fund-balance)
  (var-get total-fund-balance)
)

;; Get emergency fund balance
(define-read-only (get-emergency-fund-balance)
  (var-get emergency-fund-balance)
)

;; Get total fund balance (including emergency)
(define-read-only (get-total-balance)
  (+ (var-get total-fund-balance) (var-get emergency-fund-balance))
)

;; Get vehicle information
(define-read-only (get-vehicle-info (vehicle-id (string-ascii 32)))
  (map-get? vehicles vehicle-id)
)

;; Get proposal details
(define-read-only (get-proposal-details (proposal-id uint))
  (map-get? purchase-proposals proposal-id)
)

;; Get vote details
(define-read-only (get-vote-details (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get contribution history
(define-read-only (get-contribution-history (contributor principal) (contribution-index uint))
  (map-get? contribution-history { contributor: contributor, contribution-index: contribution-index })
)

;; Get fund statistics
(define-read-only (get-fund-statistics)
  {
    total-fund-balance: (var-get total-fund-balance),
    emergency-fund-balance: (var-get emergency-fund-balance),
    total-contributors: (var-get total-contributors),
    next-proposal-id: (var-get next-proposal-id),
    next-vehicle-id: (var-get next-vehicle-id),
    fund-active: (var-get fund-active)
  }
)

;; Calculate ownership share
(define-read-only (calculate-ownership-share (contributor principal))
  (let ((contributor-info (get-contributor-or-default contributor)))
    (get ownership-percentage contributor-info)
  )
)

;; Get withdrawal request
(define-read-only (get-withdrawal-request (requester principal))
  (map-get? withdrawal-requests requester)
)

;; Get fund manager
(define-read-only (get-fund-manager)
  (var-get fund-manager)
)

;; Check if fund is active
(define-read-only (is-fund-active-check)
  (var-get fund-active)
)

