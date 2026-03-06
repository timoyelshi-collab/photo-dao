;; PhotoDAO - Tokenized Photography Co-Op
;; A decentralized system for sharing photography equipment and earnings

;; ===== CONSTANTS =====
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-equipment-unavailable (err u104))
(define-constant err-already-member (err u105))
(define-constant err-insufficient-tokens (err u106))
(define-constant err-invalid-dates (err u107))
(define-constant err-already-voted (err u108))
(define-constant err-proposal-not-active (err u109))
(define-constant err-equipment-reserved (err u110))

(define-constant min-stake-amount u1000000) ;; 1 STX in microSTX
(define-constant equipment-rental-fee u100000) ;; 0.1 STX per day
(define-constant membership-reward u50000) ;; 0.05 STX for participation

;; ===== DATA VARIABLES =====
(define-data-var total-members uint u0)
(define-data-var total-equipment uint u0)
(define-data-var total-earnings uint u0)
(define-data-var proposal-nonce uint u0)
(define-data-var treasury-balance uint u0)

;; ===== DATA MAPS =====

;; Member information
(define-map members
  { member: principal }
  {
    stake-amount: uint,
    tokens-earned: uint,
    join-date: uint,
    total-earnings: uint,
    reputation-score: uint,
    is-active: bool
  }
)

;; Equipment registry
(define-map equipment
  { equipment-id: uint }
  {
    owner: principal,
    equipment-type: (string-ascii 50),
    description: (string-ascii 200),
    daily-rate: uint,
    condition-score: uint,
    is-available: bool,
    total-rentals: uint,
    maintenance-due: uint
  }
)

;; Equipment reservations
(define-map reservations
  { reservation-id: uint }
  {
    equipment-id: uint,
    renter: principal,
    start-date: uint,
    end-date: uint,
    total-cost: uint,
    is-active: bool,
    is-completed: bool
  }
)

;; Governance proposals
(define-map proposals
  { proposal-id: uint }
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    amount-requested: uint,
    votes-for: uint,
    votes-against: uint,
    end-block: uint,
    is-executed: bool,
    proposal-type: (string-ascii 20)
  }
)

;; Voting records
(define-map votes
  { proposal-id: uint, voter: principal }
  { vote: bool }
)

;; Earnings tracking
(define-map earnings-pool
  { member: principal }
  { unclaimed-amount: uint }
)

;; Equipment ownership tracking
(define-map member-equipment
  { member: principal, equipment-id: uint }
  { is-owner: bool }
)

;; Reservation counter
(define-data-var reservation-counter uint u0)

;; ===== PRIVATE FUNCTIONS =====

(define-private (is-member (user principal))
  (is-some (map-get? members { member: user }))
)

(define-private (get-member-tokens (user principal))
  (default-to u0 (get tokens-earned (map-get? members { member: user })))
)

(define-private (calculate-voting-power (user principal))
  (let ((member-data (unwrap! (map-get? members { member: user }) u0)))
    (+ (get stake-amount member-data) (get tokens-earned member-data))
  )
)

(define-private (is-equipment-available (equipment-id uint))
  (default-to false (get is-available (map-get? equipment { equipment-id: equipment-id })))
)

(define-private (update-member-earnings (member principal) (amount uint))
  (let ((current-earnings (default-to u0 (get unclaimed-amount (map-get? earnings-pool { member: member })))))
    (map-set earnings-pool 
      { member: member }
      { unclaimed-amount: (+ current-earnings amount) }
    )
  )
)

(define-private (distribute-earnings (amount uint))
  (let ((total-members-count (var-get total-members)))
    (if (> total-members-count u0)
      (let ((per-member-amount (/ amount total-members-count)))
        per-member-amount
      )
      u0
    )
  )
)

;; ===== PUBLIC FUNCTIONS =====

;; Join the photography co-op
(define-public (join-coop (stake-amount uint))
  (let ((sender tx-sender))
    (asserts! (not (is-member sender)) err-already-member)
    (asserts! (>= stake-amount min-stake-amount) err-invalid-amount)
    
    ;; Transfer stake to contract
    (try! (stx-transfer? stake-amount sender (as-contract tx-sender)))
    
    ;; Add member to registry
    (map-set members
      { member: sender }
      {
        stake-amount: stake-amount,
        tokens-earned: u0,
        join-date: stacks-block-height,
        total-earnings: u0,
        reputation-score: u100,
        is-active: true
      }
    )
    
    ;; Update treasury and member count
    (var-set treasury-balance (+ (var-get treasury-balance) stake-amount))
    (var-set total-members (+ (var-get total-members) u1))
    
    (ok true)
  )
)

;; Register photography equipment
(define-public (register-equipment (equipment-type (string-ascii 50)) (description (string-ascii 200)) (daily-rate uint))
  (let ((sender tx-sender)
        (new-equipment-id (+ (var-get total-equipment) u1)))
    
    (asserts! (is-member sender) err-unauthorized)
    (asserts! (> daily-rate u0) err-invalid-amount)
    
    ;; Add equipment to registry
    (map-set equipment
      { equipment-id: new-equipment-id }
      {
        owner: sender,
        equipment-type: equipment-type,
        description: description,
        daily-rate: daily-rate,
        condition-score: u100,
        is-available: true,
        total-rentals: u0,
        maintenance-due: (+ stacks-block-height u1440) ;; ~10 days
      }
    )
    
    ;; Track ownership
    (map-set member-equipment
      { member: sender, equipment-id: new-equipment-id }
      { is-owner: true }
    )
    
    ;; Update equipment count
    (var-set total-equipment new-equipment-id)
    
    ;; Reward member for contributing equipment
    (let ((member-data (unwrap! (map-get? members { member: sender }) err-not-found)))
      (map-set members
        { member: sender }
        (merge member-data { tokens-earned: (+ (get tokens-earned member-data) membership-reward) })
      )
    )
    
    (ok new-equipment-id)
  )
)

;; Reserve equipment for specific dates
(define-public (reserve-equipment (equipment-id uint) (start-date uint) (end-date uint))
  (let ((sender tx-sender)
        (reservation-id (+ (var-get reservation-counter) u1))
        (equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) err-not-found)))
    
    (asserts! (is-member sender) err-unauthorized)
    (asserts! (is-equipment-available equipment-id) err-equipment-unavailable)
    (asserts! (> end-date start-date) err-invalid-dates)
    (asserts! (>= start-date stacks-block-height) err-invalid-dates)
    
    (let ((rental-days (- end-date start-date))
          (total-cost (* (get daily-rate equipment-data) rental-days)))
      
      ;; Transfer rental fee
      (try! (stx-transfer? total-cost sender (as-contract tx-sender)))
      
      ;; Create reservation
      (map-set reservations
        { reservation-id: reservation-id }
        {
          equipment-id: equipment-id,
          renter: sender,
          start-date: start-date,
          end-date: end-date,
          total-cost: total-cost,
          is-active: true,
          is-completed: false
        }
      )
      
      ;; Mark equipment as unavailable
      (map-set equipment
        { equipment-id: equipment-id }
        (merge equipment-data { is-available: false })
      )
      
      ;; Update earnings for equipment owner
      (let ((owner-share (/ (* total-cost u70) u100))) ;; 70% to owner
        (update-member-earnings (get owner equipment-data) owner-share)
      )
      
      ;; Add remainder to treasury
      (let ((treasury-share (/ (* total-cost u30) u100))) ;; 30% to treasury
        (var-set treasury-balance (+ (var-get treasury-balance) treasury-share))
      )
      
      ;; Update reservation counter
      (var-set reservation-counter reservation-id)
      
      (ok reservation-id)
    )
  )
)

;; Return equipment after use
(define-public (return-equipment (reservation-id uint) (condition-score uint))
  (let ((sender tx-sender)
        (reservation-data (unwrap! (map-get? reservations { reservation-id: reservation-id }) err-not-found)))
    
    (asserts! (is-eq sender (get renter reservation-data)) err-unauthorized)
    (asserts! (get is-active reservation-data) err-not-found)
    (asserts! (<= condition-score u100) err-invalid-amount)
    
    (let ((equipment-id (get equipment-id reservation-data))
          (equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) err-not-found)))
      
      ;; Update reservation status
      (map-set reservations
        { reservation-id: reservation-id }
        (merge reservation-data { is-active: false, is-completed: true })
      )
      
      ;; Update equipment availability and condition
      (map-set equipment
        { equipment-id: equipment-id }
        (merge equipment-data {
          is-available: true,
          condition-score: condition-score,
          total-rentals: (+ (get total-rentals equipment-data) u1)
        })
      )
      
      ;; Reward renter for returning equipment
      (let ((member-data (unwrap! (map-get? members { member: sender }) err-not-found)))
        (map-set members
          { member: sender }
          (merge member-data { tokens-earned: (+ (get tokens-earned member-data) (/ membership-reward u2)) })
        )
      )
      
      (ok true)
    )
  )
)

;; Contribute earnings to the co-op
(define-public (contribute-earnings (amount uint))
  (let ((sender tx-sender))
    (asserts! (is-member sender) err-unauthorized)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Transfer earnings to contract
    (try! (stx-transfer? amount sender (as-contract tx-sender)))
    
    ;; Update total earnings
    (var-set total-earnings (+ (var-get total-earnings) amount))
    
    ;; Calculate distribution amount per member
    (let ((per-member-distribution (distribute-earnings amount)))
      ;; This would ideally iterate over all members, but for simplicity,
      ;; we'll add to treasury and allow individual claims
      (var-set treasury-balance (+ (var-get treasury-balance) amount))
    )
    
    ;; Reward contributor
    (let ((member-data (unwrap! (map-get? members { member: sender }) err-not-found))
          (contribution-reward (/ amount u10))) ;; 10% bonus in tokens
      (map-set members
        { member: sender }
        (merge member-data {
          tokens-earned: (+ (get tokens-earned member-data) contribution-reward),
          total-earnings: (+ (get total-earnings member-data) amount)
        })
      )
    )
    
    (ok true)
  )
)

;; Claim earned rewards
(define-public (claim-rewards)
  (let ((sender tx-sender)
        (unclaimed-amount (default-to u0 (get unclaimed-amount (map-get? earnings-pool { member: sender })))))
    
    (asserts! (is-member sender) err-unauthorized)
    (asserts! (> unclaimed-amount u0) err-invalid-amount)
    
    ;; Transfer rewards to member
    (try! (as-contract (stx-transfer? unclaimed-amount tx-sender sender)))
    
    ;; Reset unclaimed amount
    (map-set earnings-pool
      { member: sender }
      { unclaimed-amount: u0 }
    )
    
    (ok unclaimed-amount)
  )
)

;; Create governance proposal
(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (amount-requested uint) (proposal-type (string-ascii 20)))
  (let ((sender tx-sender)
        (new-proposal-id (+ (var-get proposal-nonce) u1)))
    
    (asserts! (is-member sender) err-unauthorized)
    (asserts! (> (calculate-voting-power sender) min-stake-amount) err-insufficient-tokens)
    
    ;; Create proposal
    (map-set proposals
      { proposal-id: new-proposal-id }
      {
        proposer: sender,
        title: title,
        description: description,
        amount-requested: amount-requested,
        votes-for: u0,
        votes-against: u0,
        end-block: (+ stacks-block-height u1440), ;; ~10 days voting period
        is-executed: false,
        proposal-type: proposal-type
      }
    )
    
    ;; Update proposal counter
    (var-set proposal-nonce new-proposal-id)
    
    (ok new-proposal-id)
  )
)

;; Vote on proposal
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
  (let ((sender tx-sender)
        (proposal-data (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
        (voting-power (calculate-voting-power sender)))
    
    (asserts! (is-member sender) err-unauthorized)
    (asserts! (< stacks-block-height (get end-block proposal-data)) err-proposal-not-active)
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: sender })) err-already-voted)
    (asserts! (not (get is-executed proposal-data)) err-proposal-not-active)
    
    ;; Record vote
    (map-set votes
      { proposal-id: proposal-id, voter: sender }
      { vote: vote-for }
    )
    
    ;; Update proposal vote counts
    (if vote-for
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal-data { votes-for: (+ (get votes-for proposal-data) voting-power) })
      )
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal-data { votes-against: (+ (get votes-against proposal-data) voting-power) })
      )
    )
    
    ;; Reward voter for participation
    (let ((member-data (unwrap! (map-get? members { member: sender }) err-not-found)))
      (map-set members
        { member: sender }
        (merge member-data { tokens-earned: (+ (get tokens-earned member-data) (/ membership-reward u4)) })
      )
    )
    
    (ok true)
  )
)

;; ===== READ-ONLY FUNCTIONS =====

(define-read-only (get-member-info (member principal))
  (map-get? members { member: member })
)

(define-read-only (get-equipment-info (equipment-id uint))
  (map-get? equipment { equipment-id: equipment-id })
)

(define-read-only (get-reservation-info (reservation-id uint))
  (map-get? reservations { reservation-id: reservation-id })
)

(define-read-only (get-proposal-info (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-total-earnings)
  (var-get total-earnings)
)

(define-read-only (get-total-members)
  (var-get total-members)
)

(define-read-only (get-total-equipment)
  (var-get total-equipment)
)

(define-read-only (get-treasury-balance)
  (var-get treasury-balance)
)

(define-read-only (get-unclaimed-earnings (member principal))
  (default-to u0 (get unclaimed-amount (map-get? earnings-pool { member: member })))
)

(define-read-only (has-voted (proposal-id uint) (voter principal))
  (is-some (map-get? votes { proposal-id: proposal-id, voter: voter }))
)

(define-read-only (get-voting-power (member principal))
  (calculate-voting-power member)
)

(define-read-only (is-equipment-owner (member principal) (equipment-id uint))
  (default-to false (get is-owner (map-get? member-equipment { member: member, equipment-id: equipment-id })))
)
