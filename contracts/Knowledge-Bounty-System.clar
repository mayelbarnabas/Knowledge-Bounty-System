(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_BOUNTY_NOT_FOUND (err u101))
(define-constant ERR_BOUNTY_EXPIRED (err u102))
(define-constant ERR_BOUNTY_NOT_EXPIRED (err u103))
(define-constant ERR_ALREADY_SUBMITTED (err u104))
(define-constant ERR_INSUFFICIENT_FUNDS (err u105))
(define-constant ERR_INVALID_ANSWER (err u106))
(define-constant ERR_CANNOT_VOTE_OWN (err u107))

(define-constant ERR_INVALID_RATING (err u108))
(define-constant ERR_ALREADY_RATED (err u109))
(define-constant ERR_NOT_BOUNTY_CREATOR (err u110))

(define-constant MILESTONE_10 u10)
(define-constant MILESTONE_25 u25)
(define-constant MILESTONE_50 u50)
(define-constant MILESTONE_100 u100)
(define-constant REWARD_10 u100000)
(define-constant REWARD_25 u300000)
(define-constant REWARD_50 u750000)
(define-constant REWARD_100 u2000000)
(define-constant ERR_MILESTONE_NOT_REACHED (err u113))
(define-constant ERR_MILESTONE_CLAIMED (err u114))

(define-data-var next-bounty-id uint u1)
(define-data-var next-answer-id uint u1)

(define-map bounties
  { bounty-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    reward: uint,
    expiry-block: uint,
    winner: (optional principal),
    status: (string-ascii 20)
  }
)

(define-map answers
  { answer-id: uint }
  {
    bounty-id: uint,
    author: principal,
    content: (string-ascii 1000),
    votes: uint,
    created-block: uint
  }
)

(define-map user-answers
  { bounty-id: uint, author: principal }
  { answer-id: uint }
)

(define-map votes
  { answer-id: uint, voter: principal }
  { voted: bool }
)

(define-map user-stats
  { user: principal }
  {
    bounties-created: uint,
    answers-submitted: uint,
    bounties-won: uint,
    total-earned: uint
  }
)

(define-public (create-bounty (title (string-ascii 100)) (description (string-ascii 500)) (reward uint) (duration-blocks uint))
  (let ((bounty-id (var-get next-bounty-id))
        (expiry-block (+ stacks-block-height duration-blocks)))
    (try! (stx-transfer? reward tx-sender (as-contract tx-sender)))
    (map-set bounties 
      { bounty-id: bounty-id }
      {
        creator: tx-sender,
        title: title,
        description: description,
        reward: reward,
        expiry-block: expiry-block,
        winner: none,
        status: "active"
      }
    )
    (update-user-stats tx-sender u1 u0 u0 u0)
    (var-set next-bounty-id (+ bounty-id u1))
    (ok bounty-id)
  )
)

(define-public (submit-answer (bounty-id uint) (content (string-ascii 1000)))
  (let ((bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR_BOUNTY_NOT_FOUND))
        (answer-id (var-get next-answer-id)))
    (asserts! (< stacks-block-height (get expiry-block bounty)) ERR_BOUNTY_EXPIRED)
    (asserts! (is-eq (get status bounty) "active") ERR_BOUNTY_EXPIRED)
    (asserts! (is-none (map-get? user-answers { bounty-id: bounty-id, author: tx-sender })) ERR_ALREADY_SUBMITTED)
    (asserts! (> (len content) u0) ERR_INVALID_ANSWER)
    
    (map-set answers
      { answer-id: answer-id }
      {
        bounty-id: bounty-id,
        author: tx-sender,
        content: content,
        votes: u0,
        created-block: stacks-block-height
      }
    )
    (map-set user-answers
      { bounty-id: bounty-id, author: tx-sender }
      { answer-id: answer-id }
    )
    (update-user-stats tx-sender u0 u1 u0 u0)
    (var-set next-answer-id (+ answer-id u1))
    (ok answer-id)
  )
)

(define-public (vote-answer (answer-id uint))
  (let ((answer (unwrap! (map-get? answers { answer-id: answer-id }) ERR_INVALID_ANSWER))
        (bounty (unwrap! (map-get? bounties { bounty-id: (get bounty-id answer) }) ERR_BOUNTY_NOT_FOUND)))
    (asserts! (< stacks-block-height (get expiry-block bounty)) ERR_BOUNTY_EXPIRED)
    (asserts! (not (is-eq tx-sender (get author answer))) ERR_CANNOT_VOTE_OWN)
    (asserts! (is-none (map-get? votes { answer-id: answer-id, voter: tx-sender })) ERR_ALREADY_SUBMITTED)
    
    (map-set votes { answer-id: answer-id, voter: tx-sender } { voted: true })
    (map-set answers
      { answer-id: answer-id }
      (merge answer { votes: (+ (get votes answer) u1) })
    )
    (ok true)
  )
)

(define-public (finalize-bounty (bounty-id uint))
  (let ((bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR_BOUNTY_NOT_FOUND)))
    (asserts! (>= stacks-block-height (get expiry-block bounty)) ERR_BOUNTY_NOT_EXPIRED)
    (asserts! (is-eq (get status bounty) "active") ERR_BOUNTY_EXPIRED)
    
    (match (get-best-answer bounty-id)
      best-answer
        (let ((winner (get author best-answer)))
          (try! (as-contract (stx-transfer? (get reward bounty) tx-sender winner)))
          (map-set bounties
            { bounty-id: bounty-id }
            (merge bounty { winner: (some winner), status: "completed" })
          )
          (update-user-stats winner u0 u0 u1 (get reward bounty))
          (ok winner)
        )
        (begin
          (try! (as-contract (stx-transfer? (get reward bounty) tx-sender (get creator bounty))))
          (map-set bounties
            { bounty-id: bounty-id }
            (merge bounty { status: "expired" })
          )
          (ok (get creator bounty))
        )
    )
  )
)

(define-read-only (get-bounty (bounty-id uint))
  (map-get? bounties { bounty-id: bounty-id })
)

(define-read-only (get-answer (answer-id uint))
  (map-get? answers { answer-id: answer-id })
)

(define-read-only (get-user-answer (bounty-id uint) (author principal))
  (map-get? user-answers { bounty-id: bounty-id, author: author })
)

(define-read-only (get-user-stats (user principal))
  (default-to 
    { bounties-created: u0, answers-submitted: u0, bounties-won: u0, total-earned: u0 }
    (map-get? user-stats { user: user })
  )
)

(define-read-only (has-voted (answer-id uint) (voter principal))
  (is-some (map-get? votes { answer-id: answer-id, voter: voter }))
)

(define-private (get-best-answer (bounty-id uint))
  (let ((answer-1 (map-get? answers { answer-id: u1 }))
        (answer-2 (map-get? answers { answer-id: u2 }))
        (answer-3 (map-get? answers { answer-id: u3 })))
    (if (and (is-some answer-1) (is-eq (get bounty-id (unwrap-panic answer-1)) bounty-id))
      answer-1
      (if (and (is-some answer-2) (is-eq (get bounty-id (unwrap-panic answer-2)) bounty-id))
        answer-2
        (if (and (is-some answer-3) (is-eq (get bounty-id (unwrap-panic answer-3)) bounty-id))
          answer-3
          none
        )
      )
    )
  )
)

(define-private (update-user-stats (user principal) (bounties-delta uint) (answers-delta uint) (wins-delta uint) (earnings-delta uint))
  (let ((current-stats (get-user-stats user)))
    (map-set user-stats
      { user: user }
      {
        bounties-created: (+ (get bounties-created current-stats) bounties-delta),
        answers-submitted: (+ (get answers-submitted current-stats) answers-delta),
        bounties-won: (+ (get bounties-won current-stats) wins-delta),
        total-earned: (+ (get total-earned current-stats) earnings-delta)
      }
    )
  )
)


(define-map answer-ratings
  { answer-id: uint }
  { rating: uint, rated-by: principal }
)

(define-map user-reputation
  { user: principal }
  { total-rating-points: uint, total-ratings: uint, average-rating: uint }
)

(define-public (rate-answer (answer-id uint) (rating uint))
  (let ((answer (unwrap! (map-get? answers { answer-id: answer-id }) ERR_INVALID_ANSWER))
        (bounty-id (get bounty-id answer))
        (bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR_BOUNTY_NOT_FOUND))
        (answer-author (get author answer)))
    (asserts! (is-eq tx-sender (get creator bounty)) ERR_NOT_BOUNTY_CREATOR)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR_INVALID_RATING)
    (asserts! (is-none (map-get? answer-ratings { answer-id: answer-id })) ERR_ALREADY_RATED)
    (asserts! (is-eq (get status bounty) "completed") ERR_BOUNTY_EXPIRED)
    
    (map-set answer-ratings { answer-id: answer-id } { rating: rating, rated-by: tx-sender })
    (update-user-reputation answer-author rating)
    (ok true)
  )
)

(define-read-only (get-answer-rating (answer-id uint))
  (map-get? answer-ratings { answer-id: answer-id })
)

(define-read-only (get-user-reputation (user principal))
  (default-to 
    { total-rating-points: u0, total-ratings: u0, average-rating: u0 }
    (map-get? user-reputation { user: user })
  )
)

(define-read-only (calculate-reputation-score (user principal))
  (let ((reputation (get-user-reputation user)))
    (if (> (get total-ratings reputation) u0)
      (/ (* (get total-rating-points reputation) u100) (get total-ratings reputation))
      u0
    )
  )
)

(define-private (update-user-reputation (user principal) (new-rating uint))
  (let ((current-rep (get-user-reputation user))
        (new-total-points (+ (get total-rating-points current-rep) new-rating))
        (new-total-ratings (+ (get total-ratings current-rep) u1)))
    (map-set user-reputation
      { user: user }
      { 
        total-rating-points: new-total-points,
        total-ratings: new-total-ratings,
        average-rating: (/ new-total-points new-total-ratings)
      }
    )
  )
)

(define-constant ERR_SPONSORSHIP_AMOUNT_ZERO (err u111))
(define-constant ERR_CANNOT_SPONSOR_COMPLETED (err u112))

(define-map bounty-sponsorships
  { bounty-id: uint, sponsor: principal }
  { amount: uint, sponsored-block: uint }
)

(define-map sponsor-stats
  { sponsor: principal }
  { total-sponsored: uint, bounties-sponsored: uint }
)

(define-map bounty-total-sponsorships
  { bounty-id: uint }
  { total-amount: uint, sponsor-count: uint }
)

(define-public (sponsor-bounty (bounty-id uint) (amount uint))
  (let ((bounty (unwrap! (map-get? bounties { bounty-id: bounty-id }) ERR_BOUNTY_NOT_FOUND))
        (existing-sponsorship (map-get? bounty-sponsorships { bounty-id: bounty-id, sponsor: tx-sender }))
        (bounty-totals (default-to { total-amount: u0, sponsor-count: u0 } 
                         (map-get? bounty-total-sponsorships { bounty-id: bounty-id }))))
    (asserts! (> amount u0) ERR_SPONSORSHIP_AMOUNT_ZERO)
    (asserts! (is-eq (get status bounty) "active") ERR_CANNOT_SPONSOR_COMPLETED)
    (asserts! (< stacks-block-height (get expiry-block bounty)) ERR_BOUNTY_EXPIRED)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set bounties
      { bounty-id: bounty-id }
      (merge bounty { reward: (+ (get reward bounty) amount) })
    )
    
    (map-set bounty-sponsorships
      { bounty-id: bounty-id, sponsor: tx-sender }
      { 
        amount: (+ amount (default-to u0 (get amount existing-sponsorship))),
        sponsored-block: stacks-block-height
      }
    )
    
    (map-set bounty-total-sponsorships
      { bounty-id: bounty-id }
      { 
        total-amount: (+ (get total-amount bounty-totals) amount),
        sponsor-count: (if (is-none existing-sponsorship) 
                        (+ (get sponsor-count bounty-totals) u1)
                        (get sponsor-count bounty-totals))
      }
    )
    
    (update-sponsor-stats tx-sender amount (is-none existing-sponsorship))
    (ok true)
  )
)

(define-read-only (get-bounty-sponsorship (bounty-id uint) (sponsor principal))
  (map-get? bounty-sponsorships { bounty-id: bounty-id, sponsor: sponsor })
)

(define-read-only (get-bounty-sponsorship-totals (bounty-id uint))
  (default-to { total-amount: u0, sponsor-count: u0 }
    (map-get? bounty-total-sponsorships { bounty-id: bounty-id })
  )
)

(define-read-only (get-sponsor-stats (sponsor principal))
  (default-to { total-sponsored: u0, bounties-sponsored: u0 }
    (map-get? sponsor-stats { sponsor: sponsor })
  )
)

(define-private (update-sponsor-stats (sponsor principal) (amount uint) (is-new-bounty bool))
  (let ((current-stats (get-sponsor-stats sponsor)))
    (map-set sponsor-stats
      { sponsor: sponsor }
      {
        total-sponsored: (+ (get total-sponsored current-stats) amount),
        bounties-sponsored: (if is-new-bounty 
                              (+ (get bounties-sponsored current-stats) u1)
                              (get bounties-sponsored current-stats))
      }
    )
  )
)


(define-map contributor-milestones
  { user: principal }
  { qualified-answers: uint, milestone-10: bool, milestone-25: bool, milestone-50: bool, milestone-100: bool }
)

(define-map milestone-treasury
  { id: uint }
  { balance: uint }
)

(define-public (claim-milestone (milestone uint))
  (let ((user-milestones (default-to 
          { qualified-answers: u0, milestone-10: false, milestone-25: false, milestone-50: false, milestone-100: false }
          (map-get? contributor-milestones { user: tx-sender })))
        (qualified-count (get qualified-answers user-milestones)))
    (asserts! (or (is-eq milestone MILESTONE_10) (is-eq milestone MILESTONE_25) 
                  (is-eq milestone MILESTONE_50) (is-eq milestone MILESTONE_100)) ERR_INVALID_ANSWER)
    (asserts! (>= qualified-count milestone) ERR_MILESTONE_NOT_REACHED)
    
    (if (is-eq milestone MILESTONE_10)
      (begin
        (asserts! (not (get milestone-10 user-milestones)) ERR_MILESTONE_CLAIMED)
        (try! (as-contract (stx-transfer? REWARD_10 tx-sender tx-sender)))
        (map-set contributor-milestones { user: tx-sender }
          (merge user-milestones { milestone-10: true }))
        (ok REWARD_10))
      (if (is-eq milestone MILESTONE_25)
        (begin
          (asserts! (not (get milestone-25 user-milestones)) ERR_MILESTONE_CLAIMED)
          (try! (as-contract (stx-transfer? REWARD_25 tx-sender tx-sender)))
          (map-set contributor-milestones { user: tx-sender }
            (merge user-milestones { milestone-25: true }))
          (ok REWARD_25))
        (if (is-eq milestone MILESTONE_50)
          (begin
            (asserts! (not (get milestone-50 user-milestones)) ERR_MILESTONE_CLAIMED)
            (try! (as-contract (stx-transfer? REWARD_50 tx-sender tx-sender)))
            (map-set contributor-milestones { user: tx-sender }
              (merge user-milestones { milestone-50: true }))
            (ok REWARD_50))
          (begin
            (asserts! (not (get milestone-100 user-milestones)) ERR_MILESTONE_CLAIMED)
            (try! (as-contract (stx-transfer? REWARD_100 tx-sender tx-sender)))
            (map-set contributor-milestones { user: tx-sender }
              (merge user-milestones { milestone-100: true }))
            (ok REWARD_100)))))
  )
)

(define-read-only (get-contributor-milestones (user principal))
  (default-to 
    { qualified-answers: u0, milestone-10: false, milestone-25: false, milestone-50: false, milestone-100: false }
    (map-get? contributor-milestones { user: user })
  )
)

(define-read-only (get-next-milestone (user principal))
  (let ((milestones (get-contributor-milestones user))
        (count (get qualified-answers milestones)))
    (if (< count MILESTONE_10) 
      (some { target: MILESTONE_10, reward: REWARD_10, remaining: (- MILESTONE_10 count) })
      (if (and (>= count MILESTONE_10) (< count MILESTONE_25))
        (some { target: MILESTONE_25, reward: REWARD_25, remaining: (- MILESTONE_25 count) })
        (if (and (>= count MILESTONE_25) (< count MILESTONE_50))
          (some { target: MILESTONE_50, reward: REWARD_50, remaining: (- MILESTONE_50 count) })
          (if (and (>= count MILESTONE_50) (< count MILESTONE_100))
            (some { target: MILESTONE_100, reward: REWARD_100, remaining: (- MILESTONE_100 count) })
            none)))))
)