;; title: newsletter-ambition-decoder
;; version: 1.0.0
;; summary: Tracks the half-life of 'I'll read this later' to approximately never
;; description: A smart contract that monitors newsletter subscriptions and reading intentions,
;; calculating the decay rate of reading commitments over time.

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-NEWSLETTER-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-SUBSCRIBED (err u102))
(define-constant ERR-NOT-SUBSCRIBED (err u103))
(define-constant ERR-INVALID-TIMESTAMP (err u104))
(define-constant ERR-ALREADY-READ (err u105))
(define-constant ERR-INVALID-ID (err u106))

;; Data Variables
(define-data-var newsletter-id-nonce uint u0)
(define-data-var total-subscriptions uint u0)
(define-data-var total-read-later-marks uint u0)
(define-data-var total-actual-reads uint u0)

;; Data Maps
;; Stores newsletter subscription details
(define-map newsletters
  { newsletter-id: uint }
  {
    subscriber: principal,
    newsletter-name: (string-ascii 100),
    subscribe-timestamp: uint,
    read-later-timestamp: (optional uint),
    actual-read-timestamp: (optional uint),
    is-active: bool
  }
)

;; Tracks user subscription statistics
(define-map user-stats
  { user: principal }
  {
    total-subscriptions: uint,
    read-later-count: uint,
    actually-read-count: uint,
    unread-count: uint,
    average-delay-hours: uint
  }
)

;; Maps user to their newsletter IDs
(define-map user-newsletters
  { user: principal, index: uint }
  { newsletter-id: uint }
)

(define-map user-newsletter-count
  { user: principal }
  { count: uint }
)

;; Public Functions

;; Subscribe to a newsletter
(define-public (subscribe-newsletter (newsletter-name (string-ascii 100)) (timestamp uint))
  (let
    (
      (new-id (+ (var-get newsletter-id-nonce) u1))
      (caller tx-sender)
      (user-count (default-to u0 (get count (map-get? user-newsletter-count { user: caller }))))
    )
    ;; Validate timestamp
    (asserts! (> timestamp u0) ERR-INVALID-TIMESTAMP)
    
    ;; Create newsletter entry
    (map-set newsletters
      { newsletter-id: new-id }
      {
        subscriber: caller,
        newsletter-name: newsletter-name,
        subscribe-timestamp: timestamp,
        read-later-timestamp: none,
        actual-read-timestamp: none,
        is-active: true
      }
    )
    
    ;; Update user newsletter mapping
    (map-set user-newsletters
      { user: caller, index: user-count }
      { newsletter-id: new-id }
    )
    
    (map-set user-newsletter-count
      { user: caller }
      { count: (+ user-count u1) }
    )
    
    ;; Update user stats
    (update-user-stats-on-subscribe caller)
    
    ;; Increment counters
    (var-set newsletter-id-nonce new-id)
    (var-set total-subscriptions (+ (var-get total-subscriptions) u1))
    
    (ok new-id)
  )
)

;; Mark a newsletter as "read later"
(define-public (mark-read-later (newsletter-id uint) (timestamp uint))
  (let
    (
      (newsletter (unwrap! (map-get? newsletters { newsletter-id: newsletter-id }) ERR-NEWSLETTER-NOT-FOUND))
      (caller tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq caller (get subscriber newsletter)) ERR-NOT-AUTHORIZED)
    
    ;; Verify newsletter is active
    (asserts! (get is-active newsletter) ERR-NOT-SUBSCRIBED)
    
    ;; Verify not already read
    (asserts! (is-none (get actual-read-timestamp newsletter)) ERR-ALREADY-READ)
    
    ;; Verify timestamp is after subscription
    (asserts! (>= timestamp (get subscribe-timestamp newsletter)) ERR-INVALID-TIMESTAMP)
    
    ;; Update newsletter
    (map-set newsletters
      { newsletter-id: newsletter-id }
      (merge newsletter { read-later-timestamp: (some timestamp) })
    )
    
    ;; Update counters
    (var-set total-read-later-marks (+ (var-get total-read-later-marks) u1))
    
    ;; Update user stats
    (update-user-read-later-stats caller)
    
    (ok true)
  )
)

;; Mark newsletter as actually read
(define-public (mark-as-read (newsletter-id uint) (timestamp uint))
  (let
    (
      (newsletter (unwrap! (map-get? newsletters { newsletter-id: newsletter-id }) ERR-NEWSLETTER-NOT-FOUND))
      (caller tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq caller (get subscriber newsletter)) ERR-NOT-AUTHORIZED)
    
    ;; Verify newsletter is active
    (asserts! (get is-active newsletter) ERR-NOT-SUBSCRIBED)
    
    ;; Verify not already read
    (asserts! (is-none (get actual-read-timestamp newsletter)) ERR-ALREADY-READ)
    
    ;; Verify timestamp validity
    (asserts! (>= timestamp (get subscribe-timestamp newsletter)) ERR-INVALID-TIMESTAMP)
    
    ;; Update newsletter
    (map-set newsletters
      { newsletter-id: newsletter-id }
      (merge newsletter { actual-read-timestamp: (some timestamp) })
    )
    
    ;; Update counters
    (var-set total-actual-reads (+ (var-get total-actual-reads) u1))
    
    ;; Update user stats
    (update-user-read-stats caller)
    
    (ok true)
  )
)

;; Unsubscribe from newsletter
(define-public (unsubscribe (newsletter-id uint))
  (let
    (
      (newsletter (unwrap! (map-get? newsletters { newsletter-id: newsletter-id }) ERR-NEWSLETTER-NOT-FOUND))
      (caller tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq caller (get subscriber newsletter)) ERR-NOT-AUTHORIZED)
    
    ;; Update newsletter to inactive
    (map-set newsletters
      { newsletter-id: newsletter-id }
      (merge newsletter { is-active: false })
    )
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get newsletter details
(define-read-only (get-newsletter (newsletter-id uint))
  (map-get? newsletters { newsletter-id: newsletter-id })
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (map-get? user-stats { user: user })
)

;; Calculate reading half-life for a user (returns hours)
(define-read-only (get-reading-half-life (user principal))
  (let
    (
      (stats (default-to 
        { total-subscriptions: u0, read-later-count: u0, actually-read-count: u0, unread-count: u0, average-delay-hours: u0 }
        (map-get? user-stats { user: user })
      ))
      (read-later (get read-later-count stats))
      (actually-read (get actually-read-count stats))
    )
    (if (is-eq read-later u0)
      u0
      ;; Calculate decay rate: higher ratio = longer half-life
      (if (is-eq actually-read u0)
        u999999 ;; Nearly infinite half-life (never read)
        (/ (* (- read-later actually-read) u168) actually-read) ;; Hours in a week as base unit
      )
    )
  )
)

;; Get global statistics
(define-read-only (get-global-stats)
  {
    total-subscriptions: (var-get total-subscriptions),
    total-read-later-marks: (var-get total-read-later-marks),
    total-actual-reads: (var-get total-actual-reads),
    fulfillment-rate: (calculate-fulfillment-rate)
  }
)

;; Get user newsletter count
(define-read-only (get-user-newsletter-count (user principal))
  (default-to u0 (get count (map-get? user-newsletter-count { user: user })))
)

;; Get user newsletter ID by index
(define-read-only (get-user-newsletter-id (user principal) (index uint))
  (map-get? user-newsletters { user: user, index: index })
)

;; Private Functions

;; Update user stats on new subscription
(define-private (update-user-stats-on-subscribe (user principal))
  (let
    (
      (current-stats (default-to
        { total-subscriptions: u0, read-later-count: u0, actually-read-count: u0, unread-count: u0, average-delay-hours: u0 }
        (map-get? user-stats { user: user })
      ))
    )
    (map-set user-stats
      { user: user }
      (merge current-stats {
        total-subscriptions: (+ (get total-subscriptions current-stats) u1),
        unread-count: (+ (get unread-count current-stats) u1)
      })
    )
  )
)

;; Update user stats when marking read later
(define-private (update-user-read-later-stats (user principal))
  (let
    (
      (current-stats (default-to
        { total-subscriptions: u0, read-later-count: u0, actually-read-count: u0, unread-count: u0, average-delay-hours: u0 }
        (map-get? user-stats { user: user })
      ))
    )
    (map-set user-stats
      { user: user }
      (merge current-stats {
        read-later-count: (+ (get read-later-count current-stats) u1)
      })
    )
  )
)

;; Update user stats when actually reading
(define-private (update-user-read-stats (user principal))
  (let
    (
      (current-stats (default-to
        { total-subscriptions: u0, read-later-count: u0, actually-read-count: u0, unread-count: u0, average-delay-hours: u0 }
        (map-get? user-stats { user: user })
      ))
    )
    (map-set user-stats
      { user: user }
      (merge current-stats {
        actually-read-count: (+ (get actually-read-count current-stats) u1),
        unread-count: (if (> (get unread-count current-stats) u0)
          (- (get unread-count current-stats) u1)
          u0
        )
      })
    )
  )
)

;; Calculate global fulfillment rate (percentage)
(define-private (calculate-fulfillment-rate)
  (let
    (
      (read-later (var-get total-read-later-marks))
      (actual-reads (var-get total-actual-reads))
    )
    (if (is-eq read-later u0)
      u0
      (/ (* actual-reads u100) read-later)
    )
  )
)
