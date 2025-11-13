;; title: Gridlink
;; version: 1.0.0
;; summary: Neighborhood-controlled solar energy distribution DAO
;; description: A decentralized autonomous organization for managing solar energy production, distribution, and trading within neighborhoods

(define-fungible-token energy-credits)
(define-fungible-token carbon-credits)

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-member (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-proposal-not-found (err u104))
(define-constant err-already-voted (err u105))
(define-constant err-proposal-expired (err u106))
(define-constant err-proposal-not-passed (err u107))
(define-constant err-not-producer (err u108))
(define-constant err-invalid-rate (err u109))
(define-constant err-insufficient-carbon-balance (err u110))

(define-data-var next-member-id uint u1)
(define-data-var next-proposal-id uint u1)
(define-data-var base-energy-rate uint u100)
(define-data-var total-energy-produced uint u0)
(define-data-var total-energy-consumed uint u0)
(define-data-var carbon-rate uint u50)
(define-data-var total-carbon-saved uint u0)
(define-data-var next-carbon-tx-id uint u1)

(define-map members 
  { member-id: uint }
  { 
    address: principal,
    member-type: (string-ascii 10),
    energy-produced: uint,
    energy-consumed: uint,
    credits-earned: uint,
    credits-spent: uint,
    carbon-credits-earned: uint,
    carbon-credits-spent: uint,
    active: bool,
    joined-block: uint
  }
)

(define-map member-lookup
  { address: principal }
  { member-id: uint }
)

(define-map proposals
  { proposal-id: uint }
  {
    proposer: principal,
    proposal-type: (string-ascii 20),
    new-rate: (optional uint),
    target-member: (optional principal),
    description: (string-ascii 256),
    votes-for: uint,
    votes-against: uint,
    end-block: uint,
    executed: bool
  }
)

(define-map votes
  { proposal-id: uint, voter: principal }
  { vote: bool }
)

(define-map energy-transactions
  { tx-id: uint }
  {
    from: principal,
    to: principal,
    amount: uint,
    rate: uint,
    timestamp: uint
  }
)

(define-data-var next-tx-id uint u1)

(define-map carbon-transactions
  { tx-id: uint }
  {
    from: principal,
    to: principal,
    amount: uint,
    rate: uint,
    timestamp: uint
  }
)

(define-public (join-dao (member-type (string-ascii 10)))
  (let ((member-id (var-get next-member-id)))
    (asserts! (is-none (map-get? member-lookup { address: tx-sender })) err-not-member)
    (map-set members
      { member-id: member-id }
      {
        address: tx-sender,
        member-type: member-type,
        energy-produced: u0,
        energy-consumed: u0,
        credits-earned: u0,
        credits-spent: u0,
        carbon-credits-earned: u0,
        carbon-credits-spent: u0,
        active: true,
        joined-block: stacks-block-height
      }
    )
    (map-set member-lookup { address: tx-sender } { member-id: member-id })
    (var-set next-member-id (+ member-id u1))
    (ok member-id)
  )
)

(define-public (produce-energy (amount uint))
  (let ((member-data (unwrap! (get-member-data tx-sender) err-not-member)))
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (get active member-data) err-not-member)
    (let ((credits-to-mint (* amount (var-get base-energy-rate)))
          (carbon-credits-to-mint (* amount (var-get carbon-rate))))
      (try! (ft-mint? energy-credits credits-to-mint tx-sender))
      (try! (ft-mint? carbon-credits carbon-credits-to-mint tx-sender))
      (map-set members
        { member-id: (unwrap-panic (get member-id (map-get? member-lookup { address: tx-sender }))) }
        (merge member-data {
          energy-produced: (+ (get energy-produced member-data) amount),
          credits-earned: (+ (get credits-earned member-data) credits-to-mint),
          carbon-credits-earned: (+ (get carbon-credits-earned member-data) carbon-credits-to-mint)
        })
      )
      (var-set total-energy-produced (+ (var-get total-energy-produced) amount))
      (var-set total-carbon-saved (+ (var-get total-carbon-saved) carbon-credits-to-mint))
      (ok { energy-credits: credits-to-mint, carbon-credits: carbon-credits-to-mint })
    )
  )
)

(define-public (buy-energy (amount uint) (from principal))
  (let ((buyer-data (unwrap! (get-member-data tx-sender) err-not-member))
        (seller-data (unwrap! (get-member-data from) err-not-member)))
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (get active buyer-data) err-not-member)
    (asserts! (get active seller-data) err-not-member)
    (let ((cost (* amount (var-get base-energy-rate)))
          (tx-id (var-get next-tx-id)))
      (asserts! (>= (ft-get-balance energy-credits tx-sender) cost) err-insufficient-balance)
      (try! (ft-transfer? energy-credits cost tx-sender from))
      (map-set members
        { member-id: (unwrap-panic (get member-id (map-get? member-lookup { address: tx-sender }))) }
        (merge buyer-data {
          energy-consumed: (+ (get energy-consumed buyer-data) amount),
          credits-spent: (+ (get credits-spent buyer-data) cost)
        })
      )
      (map-set energy-transactions
        { tx-id: tx-id }
        {
          from: from,
          to: tx-sender,
          amount: amount,
          rate: (var-get base-energy-rate),
          timestamp: stacks-block-height
        }
      )
      (var-set next-tx-id (+ tx-id u1))
      (var-set total-energy-consumed (+ (var-get total-energy-consumed) amount))
      (update-reputation tx-sender (var-get reputation-multiplier-transaction))
      (ok tx-id)
    )
  )
)

(define-public (trade-carbon-credits (amount uint) (to principal) (rate uint))
  (let ((seller-data (unwrap! (get-member-data tx-sender) err-not-member))
        (buyer-data (unwrap! (get-member-data to) err-not-member)))
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (> rate u0) err-invalid-rate)
    (asserts! (get active seller-data) err-not-member)
    (asserts! (get active buyer-data) err-not-member)
    (let ((total-cost (* amount rate))
          (tx-id (var-get next-carbon-tx-id)))
      (asserts! (>= (ft-get-balance carbon-credits tx-sender) amount) err-insufficient-carbon-balance)
      (asserts! (>= (ft-get-balance energy-credits to) total-cost) err-insufficient-balance)
      (try! (ft-transfer? carbon-credits amount tx-sender to))
      (try! (ft-transfer? energy-credits total-cost to tx-sender))
      (map-set members
        { member-id: (unwrap-panic (get member-id (map-get? member-lookup { address: tx-sender }))) }
        (merge seller-data {
          credits-earned: (+ (get credits-earned seller-data) total-cost),
          carbon-credits-spent: (+ (get carbon-credits-spent seller-data) amount)
        })
      )
      (map-set members
        { member-id: (unwrap-panic (get member-id (map-get? member-lookup { address: to }))) }
        (merge buyer-data {
          credits-spent: (+ (get credits-spent buyer-data) total-cost),
          carbon-credits-earned: (+ (get carbon-credits-earned buyer-data) amount)
        })
      )
      (map-set carbon-transactions
        { tx-id: tx-id }
        {
          from: tx-sender,
          to: to,
          amount: amount,
          rate: rate,
          timestamp: stacks-block-height
        }
      )
      (var-set next-carbon-tx-id (+ tx-id u1))
      (update-reputation tx-sender (var-get reputation-multiplier-carbon))
      (update-reputation to (var-get reputation-multiplier-carbon))
      (ok tx-id)
    )
  )
)

(define-public (create-proposal (proposal-type (string-ascii 20)) (new-rate (optional uint)) (target-member (optional principal)) (description (string-ascii 256)))
  (let ((proposer-data (unwrap! (get-member-data tx-sender) err-not-member))
        (proposal-id (var-get next-proposal-id)))
    (asserts! (get active proposer-data) err-not-member)
    (map-set proposals
      { proposal-id: proposal-id }
      {
        proposer: tx-sender,
        proposal-type: proposal-type,
        new-rate: new-rate,
        target-member: target-member,
        description: description,
        votes-for: u0,
        votes-against: u0,
        end-block: (+ stacks-block-height u144),
        executed: false
      }
    )
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote bool))
  (let ((proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-proposal-not-found))
        (member-data (unwrap! (get-member-data tx-sender) err-not-member)))
    (asserts! (get active member-data) err-not-member)
    (asserts! (<= stacks-block-height (get end-block proposal)) err-proposal-expired)
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender })) err-already-voted)
    (map-set votes { proposal-id: proposal-id, voter: tx-sender } { vote: vote })
    (if vote
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal { votes-for: (+ (get votes-for proposal) u1) })
      )
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal { votes-against: (+ (get votes-against proposal) u1) })
      )
    )
    (update-reputation tx-sender (var-get reputation-multiplier-voting))
    (ok true)
  )
)

(define-public (execute-proposal (proposal-id uint))
  (let ((proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-proposal-not-found)))
    (asserts! (> stacks-block-height (get end-block proposal)) err-proposal-expired)
    (asserts! (not (get executed proposal)) err-proposal-not-found)
    (asserts! (> (get votes-for proposal) (get votes-against proposal)) err-proposal-not-passed)
    (if (is-eq (get proposal-type proposal) "rate-change")
      (begin
        (var-set base-energy-rate (unwrap! (get new-rate proposal) err-invalid-rate))
        (map-set proposals { proposal-id: proposal-id } (merge proposal { executed: true }))
        (ok true)
      )
      (begin
        (map-set proposals { proposal-id: proposal-id } (merge proposal { executed: true }))
        (ok true)
      )
    )
  )
)

(define-public (deactivate-member)
  (let ((member-data (unwrap! (get-member-data tx-sender) err-not-member)))
    (map-set members
      { member-id: (unwrap-panic (get member-id (map-get? member-lookup { address: tx-sender }))) }
      (merge member-data { active: false })
    )
    (ok true)
  )
)

(define-read-only (get-member-data (address principal))
  (match (map-get? member-lookup { address: address })
    member-lookup-data (map-get? members { member-id: (get member-id member-lookup-data) })
    none
  )
)

(define-read-only (get-member-by-id (member-id uint))
  (map-get? members { member-id: member-id })
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-energy-stats)
  {
    total-produced: (var-get total-energy-produced),
    total-consumed: (var-get total-energy-consumed),
    base-rate: (var-get base-energy-rate),
    efficiency: (if (> (var-get total-energy-produced) u0)
                   (/ (* (var-get total-energy-consumed) u100) (var-get total-energy-produced))
                   u0)
  }
)

(define-read-only (get-member-count)
  (- (var-get next-member-id) u1)
)

(define-read-only (get-proposal-count)
  (- (var-get next-proposal-id) u1)
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-transaction (tx-id uint))
  (map-get? energy-transactions { tx-id: tx-id })
)

(define-read-only (get-user-balance (address principal))
  (ft-get-balance energy-credits address)
)

(define-read-only (get-total-supply)
  (ft-get-supply energy-credits)
)

(define-read-only (get-carbon-stats)
  {
    total-carbon-saved: (var-get total-carbon-saved),
    carbon-rate: (var-get carbon-rate),
    total-carbon-supply: (ft-get-supply carbon-credits),
    carbon-efficiency: (if (> (var-get total-energy-produced) u0)
                        (/ (* (var-get total-carbon-saved) u100) (var-get total-energy-produced))
                        u0)
  }
)

(define-read-only (get-carbon-balance (address principal))
  (ft-get-balance carbon-credits address)
)

(define-read-only (get-carbon-transaction (tx-id uint))
  (map-get? carbon-transactions { tx-id: tx-id })
)

(define-read-only (get-environmental-impact)
  {
    total-carbon-saved: (var-get total-carbon-saved),
    energy-produced: (var-get total-energy-produced),
    carbon-per-energy-unit: (var-get carbon-rate),
    community-impact-score: (if (> (get-member-count) u0)
                              (/ (var-get total-carbon-saved) (get-member-count))
                              u0)
  }
)

(define-data-var green-reward-period uint u144)
(define-data-var green-bonus-rate uint u1)
(define-data-var green-bonus-cap uint u1000000)
(define-constant err-not-eligible (err u111))
(define-constant err-already-claimed (err u112))

(define-map reputation-scores principal uint)

(define-data-var reputation-multiplier-transaction uint u10)
(define-data-var reputation-multiplier-time uint u5)
(define-data-var reputation-multiplier-carbon uint u20)
(define-data-var reputation-multiplier-voting uint u15)

(define-constant err-invalid-authorization (err u403))
(define-constant err-invalid-input (err u400))

(define-private (update-reputation (member principal) (points uint))
  (let ((current-score (default-to u0 (map-get? reputation-scores member))))
    (map-set reputation-scores member (+ current-score points))
  )
)

(define-read-only (get-member-reputation (member principal))
  (default-to u0 (map-get? reputation-scores member))
)

(define-read-only (get-member-tier (member principal))
  (let ((score (get-member-reputation member)))
    (if (<= score u99)
      "Bronze"
      (if (<= score u249)
        "Silver"
        (if (<= score u499)
          "Gold"
          "Platinum"
        )
      )
    )
  )
)

(define-public (calculate-time-reputation (member principal) (days-in-dao uint))
  (begin
    (asserts! (is-eq tx-sender member) err-invalid-authorization)
    (asserts! (> days-in-dao u0) err-invalid-input)
    (let ((time-points (* days-in-dao (var-get reputation-multiplier-time))))
      (update-reputation member time-points)
      (ok time-points)
    )
  )
)

(define-map green-claims
  { member-id: uint }
  { last-period: uint }
)

(define-read-only (green-current-period)
  (/ stacks-block-height (var-get green-reward-period))
)

(define-read-only (green-can-claim (address principal))
  (match (get-member-data address)
    member-data
      (let ((prod (get energy-produced member-data))
            (cons (get energy-consumed member-data))
            (mid (unwrap-panic (get member-id (map-get? member-lookup { address: address }))))
            (period (green-current-period)))
        (let ((surplus (if (> prod cons) (- prod cons) u0))
              (last (default-to u0 (get last-period (map-get? green-claims { member-id: mid })))))
          (and (> surplus u0) (> period last))
        )
      )
    false
  )
)

(define-read-only (green-preview (address principal))
  (match (get-member-data address)
    member-data
      (let ((prod (get energy-produced member-data))
            (cons (get energy-consumed member-data)))
        (let ((surplus (if (> prod cons) (- prod cons) u0))
              (raw (* surplus (var-get green-bonus-rate))))
          {
            surplus: surplus,
            bonus: (if (> raw (var-get green-bonus-cap)) (var-get green-bonus-cap) raw)
          }
        )
      )
    { surplus: u0, bonus: u0 }
  )
)

(define-public (green-claim)
  (let ((member-data (unwrap! (get-member-data tx-sender) err-not-member))
        (mid (unwrap-panic (get member-id (map-get? member-lookup { address: tx-sender }))))
        (period (green-current-period))
        (prod (get energy-produced member-data))
        (cons (get energy-consumed member-data)))
    (let ((surplus (if (> prod cons) (- prod cons) u0)))
      (asserts! (> surplus u0) err-not-eligible)
      (let ((last (default-to u0 (get last-period (map-get? green-claims { member-id: mid })))))
        (asserts! (> period last) err-already-claimed)
        (let ((raw (* surplus (var-get green-bonus-rate)))
              (bonus (if (> raw (var-get green-bonus-cap)) (var-get green-bonus-cap) raw)))
          (asserts! (> bonus u0) err-not-eligible)
          (try! (ft-mint? carbon-credits bonus tx-sender))
          (map-set members
            { member-id: mid }
            (merge member-data {
              carbon-credits-earned: (+ (get carbon-credits-earned member-data) bonus)
            })
          )
          (map-set green-claims { member-id: mid } { last-period: period })
          (ok bonus)
        )
      )
    )
  )
)
