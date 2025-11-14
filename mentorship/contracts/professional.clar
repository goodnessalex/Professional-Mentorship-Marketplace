;; Professional Mentorship Marketplace Smart Contract
;; A decentralized platform connecting mentors and mentees with secure payments and reviews

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-session-not-active (err u105))
(define-constant err-session-not-completed (err u106))
(define-constant err-already-reviewed (err u107))
(define-constant err-invalid-rating (err u108))
(define-constant err-insufficient-balance (err u109))
(define-constant err-session-already-completed (err u110))

;; Data Variables
(define-data-var platform-fee-percent uint u5) ;; 5% platform fee
(define-data-var next-mentor-id uint u1)
(define-data-var next-session-id uint u1)
(define-data-var next-review-id uint u1)

;; Data Maps
(define-map mentors
  principal
  {
    hourly-rate: uint,
    expertise: (string-ascii 100),
    bio: (string-utf8 500),
    total-sessions: uint,
    average-rating: uint,
    total-earned: uint,
    is-active: bool
  }
)

(define-map sessions
  uint
  {
    mentor: principal,
    mentee: principal,
    amount: uint,
    duration-hours: uint,
    status: (string-ascii 20),
    created-at: uint,
    completed-at: (optional uint),
    escrow-released: bool
  }
)

(define-map reviews
  uint
  {
    session-id: uint,
    reviewer: principal,
    rating: uint,
    comment: (string-utf8 500),
    created-at: uint
  }
)

(define-map session-escrow uint uint)
(define-map mentee-sessions principal (list 100 uint))
(define-map mentor-sessions principal (list 100 uint))
(define-map mentor-reviews principal (list 100 uint))

;; Read-Only Functions
(define-read-only (get-mentor (mentor-address principal))
  (ok (map-get? mentors mentor-address))
)

(define-read-only (get-session (session-id uint))
  (ok (map-get? sessions session-id))
)

(define-read-only (get-review (review-id uint))
  (ok (map-get? reviews review-id))
)

(define-read-only (get-platform-fee-percent)
  (ok (var-get platform-fee-percent))
)

(define-read-only (get-mentee-sessions (mentee principal))
  (ok (default-to (list) (map-get? mentee-sessions mentee)))
)

(define-read-only (get-mentor-sessions (mentor principal))
  (ok (default-to (list) (map-get? mentor-sessions mentor)))
)

(define-read-only (get-mentor-reviews (mentor principal))
  (ok (default-to (list) (map-get? mentor-reviews mentor)))
)

(define-read-only (calculate-platform-fee (amount uint))
  (ok (/ (* amount (var-get platform-fee-percent)) u100))
)

;; Public Functions

;; Register as a mentor
(define-public (register-mentor (hourly-rate uint) (expertise (string-ascii 100)) (bio (string-utf8 500)))
  (begin
    (asserts! (> hourly-rate u0) err-invalid-amount)
    (asserts! (is-none (map-get? mentors tx-sender)) err-already-exists)
    (ok (map-set mentors tx-sender {
      hourly-rate: hourly-rate,
      expertise: expertise,
      bio: bio,
      total-sessions: u0,
      average-rating: u0,
      total-earned: u0,
      is-active: true
    }))
  )
)

;; Update mentor profile
(define-public (update-mentor-profile (hourly-rate uint) (expertise (string-ascii 100)) (bio (string-utf8 500)))
  (let ((mentor-data (unwrap! (map-get? mentors tx-sender) err-not-found)))
    (asserts! (> hourly-rate u0) err-invalid-amount)
    (ok (map-set mentors tx-sender (merge mentor-data {
      hourly-rate: hourly-rate,
      expertise: expertise,
      bio: bio
    })))
  )
)

;; Toggle mentor active status
(define-public (toggle-mentor-status)
  (let ((mentor-data (unwrap! (map-get? mentors tx-sender) err-not-found)))
    (ok (map-set mentors tx-sender (merge mentor-data {
      is-active: (not (get is-active mentor-data))
    })))
  )
)

;; Book a mentorship session
(define-public (book-session (mentor principal) (duration-hours uint))
  (let (
    (mentor-data (unwrap! (map-get? mentors mentor) err-not-found))
    (session-id (var-get next-session-id))
    (total-amount (* (get hourly-rate mentor-data) duration-hours))
    (mentee-session-list (default-to (list) (map-get? mentee-sessions tx-sender)))
    (mentor-session-list (default-to (list) (map-get? mentor-sessions mentor)))
  )
    (asserts! (get is-active mentor-data) err-unauthorized)
    (asserts! (> duration-hours u0) err-invalid-amount)
    (asserts! (> total-amount u0) err-invalid-amount)
    
    ;; Transfer funds to escrow
    (try! (stx-transfer? total-amount tx-sender (as-contract tx-sender)))
    
    ;; Store escrow amount
    (map-set session-escrow session-id total-amount)
    
    ;; Create session
    (map-set sessions session-id {
      mentor: mentor,
      mentee: tx-sender,
      amount: total-amount,
      duration-hours: duration-hours,
      status: "active",
      created-at: block-height,
      completed-at: none,
      escrow-released: false
    })
    
    ;; Update session lists
    (map-set mentee-sessions tx-sender (unwrap-panic (as-max-len? (append mentee-session-list session-id) u100)))
    (map-set mentor-sessions mentor (unwrap-panic (as-max-len? (append mentor-session-list session-id) u100)))
    
    ;; Increment session ID
    (var-set next-session-id (+ session-id u1))
    (ok session-id)
  )
)

;; Complete a session (by mentor)
(define-public (complete-session (session-id uint))
  (let ((session-data (unwrap! (map-get? sessions session-id) err-not-found)))
    (asserts! (is-eq tx-sender (get mentor session-data)) err-unauthorized)
    (asserts! (is-eq (get status session-data) "active") err-session-not-active)
    (ok (map-set sessions session-id (merge session-data {
      status: "completed",
      completed-at: (some block-height)
    })))
  )
)

;; Release payment (by mentee after session completion)
(define-public (release-payment (session-id uint))
  (let (
    (session-data (unwrap! (map-get? sessions session-id) err-not-found))
    (escrow-amount (unwrap! (map-get? session-escrow session-id) err-not-found))
    (platform-fee (/ (* escrow-amount (var-get platform-fee-percent)) u100))
    (mentor-payment (- escrow-amount platform-fee))
    (mentor-data (unwrap! (map-get? mentors (get mentor session-data)) err-not-found))
  )
    (asserts! (is-eq tx-sender (get mentee session-data)) err-unauthorized)
    (asserts! (is-eq (get status session-data) "completed") err-session-not-completed)
    (asserts! (not (get escrow-released session-data)) err-session-already-completed)
    
    ;; Transfer payment to mentor
    (try! (as-contract (stx-transfer? mentor-payment tx-sender (get mentor session-data))))
    
    ;; Transfer platform fee to contract owner
    (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
    
    ;; Update session
    (map-set sessions session-id (merge session-data {
      escrow-released: true
    }))
    
    ;; Update mentor stats
    (map-set mentors (get mentor session-data) (merge mentor-data {
      total-sessions: (+ (get total-sessions mentor-data) u1),
      total-earned: (+ (get total-earned mentor-data) mentor-payment)
    }))
    
    ;; Remove from escrow
    (map-delete session-escrow session-id)
    (ok true)
  )
)

;; Cancel session (before completion, by either party)
(define-public (cancel-session (session-id uint))
  (let (
    (session-data (unwrap! (map-get? sessions session-id) err-not-found))
    (escrow-amount (unwrap! (map-get? session-escrow session-id) err-not-found))
  )
    (asserts! 
      (or (is-eq tx-sender (get mentor session-data)) (is-eq tx-sender (get mentee session-data))) 
      err-unauthorized
    )
    (asserts! (is-eq (get status session-data) "active") err-session-not-active)
    
    ;; Refund mentee
    (try! (as-contract (stx-transfer? escrow-amount tx-sender (get mentee session-data))))
    
    ;; Update session
    (map-set sessions session-id (merge session-data {
      status: "cancelled",
      escrow-released: true
    }))
    
    ;; Remove from escrow
    (map-delete session-escrow session-id)
    (ok true)
  )
)

;; Leave a review
(define-public (leave-review (session-id uint) (rating uint) (comment (string-utf8 500)))
  (let (
    (session-data (unwrap! (map-get? sessions session-id) err-not-found))
    (review-id (var-get next-review-id))
    (mentor-data (unwrap! (map-get? mentors (get mentor session-data)) err-not-found))
    (mentor-review-list (default-to (list) (map-get? mentor-reviews (get mentor session-data))))
  )
    (asserts! (is-eq tx-sender (get mentee session-data)) err-unauthorized)
    (asserts! (get escrow-released session-data) err-session-not-completed)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
    
    ;; Create review
    (map-set reviews review-id {
      session-id: session-id,
      reviewer: tx-sender,
      rating: rating,
      comment: comment,
      created-at: block-height
    })
    
    ;; Update mentor review list
    (map-set mentor-reviews (get mentor session-data) 
      (unwrap-panic (as-max-len? (append mentor-review-list review-id) u100)))
    
    ;; Calculate new average rating
    (let (
      (total-sessions (get total-sessions mentor-data))
      (current-avg (get average-rating mentor-data))
      (new-avg (if (is-eq total-sessions u0)
        rating
        (/ (+ (* current-avg total-sessions) rating) (+ total-sessions u1))))
    )
      (map-set mentors (get mentor session-data) (merge mentor-data {
        average-rating: new-avg
      }))
    )
    
    ;; Increment review ID
    (var-set next-review-id (+ review-id u1))
    (ok review-id)
  )
)

;; Admin function to update platform fee
(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u20) err-invalid-amount) ;; Max 20% fee
    (ok (var-set platform-fee-percent new-fee))
  )
)

;; Emergency withdrawal (only for unclaimed escrow after dispute period)
(define-public (emergency-withdraw (session-id uint))
  (let (
    (session-data (unwrap! (map-get? sessions session-id) err-not-found))
    (escrow-amount (unwrap! (map-get? session-escrow session-id) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get escrow-released session-data)) err-session-already-completed)
    ;; Allow only after 1000 blocks (~1 week) of dispute period
    (asserts! (> block-height (+ (get created-at session-data) u1000)) err-unauthorized)
    
    (try! (as-contract (stx-transfer? escrow-amount tx-sender contract-owner)))
    (map-delete session-escrow session-id)
    (ok true)
  )
)