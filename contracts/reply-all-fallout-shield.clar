;; title: reply-all-fallout-shield
;; version: 1.0.0
;; summary: Contains accidental reply-all incidents with diplomatic apologies and GIFs
;; description: A smart contract that tracks reply-all email incidents, manages apologies,
;; and maintains reputation scores for incident handling and resolution.

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INCIDENT-NOT-FOUND (err u201))
(define-constant ERR-ALREADY-RESOLVED (err u202))
(define-constant ERR-APOLOGY-EXISTS (err u203))
(define-constant ERR-INVALID-SEVERITY (err u204))
(define-constant ERR-NOT-PARTICIPANT (err u205))
(define-constant ERR-INVALID-GIF (err u206))
(define-constant ERR-SELF-ACCEPT (err u207))

;; Severity levels
(define-constant SEVERITY-LOW u1)
(define-constant SEVERITY-MEDIUM u2)
(define-constant SEVERITY-HIGH u3)
(define-constant SEVERITY-CRITICAL u4)

;; Reputation constants
(define-constant INITIAL-REPUTATION u1000)
(define-constant INCIDENT-PENALTY u50)
(define-constant RESOLUTION-BONUS u30)

;; Data Variables
(define-data-var incident-id-nonce uint u0)
(define-data-var total-incidents uint u0)
(define-data-var total-apologies uint u0)
(define-data-var total-resolutions uint u0)

;; Data Maps

;; Stores incident details
(define-map incidents
  { incident-id: uint }
  {
    originator: principal,
    thread-name: (string-ascii 200),
    timestamp: uint,
    severity: uint,
    participant-count: uint,
    is-resolved: bool,
    apology-submitted: bool,
    apology-gif-url: (optional (string-ascii 200)),
    acceptance-count: uint
  }
)

;; Maps incident to participants
(define-map incident-participants
  { incident-id: uint, participant-index: uint }
  { participant: principal }
)

;; Tracks if participant accepted apology
(define-map apology-acceptances
  { incident-id: uint, participant: principal }
  { accepted: bool, acceptance-timestamp: uint }
)

;; User reputation scores
(define-map user-reputation
  { user: principal }
  {
    reputation-score: uint,
    incidents-caused: uint,
    incidents-involved: uint,
    apologies-given: uint,
    apologies-received: uint
  }
)

;; User incident history
(define-map user-incident-count
  { user: principal }
  { count: uint }
)

(define-map user-incidents
  { user: principal, index: uint }
  { incident-id: uint }
)

;; Public Functions

;; Log a reply-all incident
(define-public (log-incident 
    (thread-name (string-ascii 200)) 
    (participants (list 20 principal))
    (severity uint)
    (timestamp uint))
  (let
    (
      (new-id (+ (var-get incident-id-nonce) u1))
      (caller tx-sender)
      (participant-count (len participants))
    )
    ;; Validate severity
    (asserts! (and (>= severity SEVERITY-LOW) (<= severity SEVERITY-CRITICAL)) ERR-INVALID-SEVERITY)
    
    ;; Create incident record
    (map-set incidents
      { incident-id: new-id }
      {
        originator: caller,
        thread-name: thread-name,
        timestamp: timestamp,
        severity: severity,
        participant-count: participant-count,
        is-resolved: false,
        apology-submitted: false,
        apology-gif-url: none,
        acceptance-count: u0
      }
    )
    
    ;; Store participants
    (store-participant participants new-id)
    
    ;; Update user incident tracking
    (update-user-incident-history caller new-id)
    
    ;; Update reputation (penalty for causing incident)
    (apply-incident-penalty caller severity)
    
    ;; Increment global counters
    (var-set incident-id-nonce new-id)
    (var-set total-incidents (+ (var-get total-incidents) u1))
    
    (ok new-id)
  )
)

;; Submit apology for an incident
(define-public (submit-apology (incident-id uint) (gif-url (string-ascii 200)))
  (let
    (
      (incident (unwrap! (map-get? incidents { incident-id: incident-id }) ERR-INCIDENT-NOT-FOUND))
      (caller tx-sender)
    )
    ;; Verify caller is the originator
    (asserts! (is-eq caller (get originator incident)) ERR-NOT-AUTHORIZED)
    
    ;; Verify incident not resolved
    (asserts! (not (get is-resolved incident)) ERR-ALREADY-RESOLVED)
    
    ;; Verify no apology exists yet
    (asserts! (not (get apology-submitted incident)) ERR-APOLOGY-EXISTS)
    
    ;; Validate GIF URL (basic check)
    (asserts! (> (len gif-url) u0) ERR-INVALID-GIF)
    
    ;; Update incident with apology
    (map-set incidents
      { incident-id: incident-id }
      (merge incident {
        apology-submitted: true,
        apology-gif-url: (some gif-url)
      })
    )
    
    ;; Update user stats
    (update-apology-stats caller true)
    
    ;; Increment counter
    (var-set total-apologies (+ (var-get total-apologies) u1))
    
    (ok true)
  )
)

;; Accept an apology
(define-public (accept-apology (incident-id uint))
  (let
    (
      (incident (unwrap! (map-get? incidents { incident-id: incident-id }) ERR-INCIDENT-NOT-FOUND))
      (caller tx-sender)
    )
    ;; Verify apology was submitted
    (asserts! (get apology-submitted incident) ERR-NOT-AUTHORIZED)
    
    ;; Verify caller is not the originator
    (asserts! (not (is-eq caller (get originator incident))) ERR-SELF-ACCEPT)
    
    ;; Verify incident not resolved yet
    (asserts! (not (get is-resolved incident)) ERR-ALREADY-RESOLVED)
    
    ;; Verify caller is a participant
    (asserts! (is-participant incident-id caller) ERR-NOT-PARTICIPANT)
    
    ;; Record acceptance
    (map-set apology-acceptances
      { incident-id: incident-id, participant: caller }
      { accepted: true, acceptance-timestamp: stacks-block-height }
    )
    
    ;; Update incident acceptance count
    (map-set incidents
      { incident-id: incident-id }
      (merge incident {
        acceptance-count: (+ (get acceptance-count incident) u1)
      })
    )
    
    ;; Update stats for person receiving apology
    (update-apology-stats caller false)
    
    (ok true)
  )
)

;; Escalate incident severity
(define-public (escalate-incident (incident-id uint))
  (let
    (
      (incident (unwrap! (map-get? incidents { incident-id: incident-id }) ERR-INCIDENT-NOT-FOUND))
      (caller tx-sender)
      (current-severity (get severity incident))
    )
    ;; Verify caller is originator or participant
    (asserts! 
      (or 
        (is-eq caller (get originator incident))
        (is-participant incident-id caller)
      )
      ERR-NOT-AUTHORIZED
    )
    
    ;; Verify not already at max severity
    (asserts! (< current-severity SEVERITY-CRITICAL) ERR-INVALID-SEVERITY)
    
    ;; Verify not resolved
    (asserts! (not (get is-resolved incident)) ERR-ALREADY-RESOLVED)
    
    ;; Increase severity
    (map-set incidents
      { incident-id: incident-id }
      (merge incident {
        severity: (+ current-severity u1)
      })
    )
    
    (ok true)
  )
)

;; Resolve an incident
(define-public (resolve-incident (incident-id uint))
  (let
    (
      (incident (unwrap! (map-get? incidents { incident-id: incident-id }) ERR-INCIDENT-NOT-FOUND))
      (caller tx-sender)
    )
    ;; Verify caller is the originator
    (asserts! (is-eq caller (get originator incident)) ERR-NOT-AUTHORIZED)
    
    ;; Verify not already resolved
    (asserts! (not (get is-resolved incident)) ERR-ALREADY-RESOLVED)
    
    ;; Mark as resolved
    (map-set incidents
      { incident-id: incident-id }
      (merge incident { is-resolved: true })
    )
    
    ;; Apply reputation bonus
    (apply-resolution-bonus caller)
    
    ;; Increment counter
    (var-set total-resolutions (+ (var-get total-resolutions) u1))
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get incident details
(define-read-only (get-incident (incident-id uint))
  (map-get? incidents { incident-id: incident-id })
)

;; Check incident status
(define-read-only (get-incident-status (incident-id uint))
  (match (map-get? incidents { incident-id: incident-id })
    incident (ok {
      is-resolved: (get is-resolved incident),
      apology-submitted: (get apology-submitted incident),
      acceptance-count: (get acceptance-count incident),
      participant-count: (get participant-count incident)
    })
    ERR-INCIDENT-NOT-FOUND
  )
)

;; Get user reputation
(define-read-only (get-user-reputation (user principal))
  (default-to
    {
      reputation-score: INITIAL-REPUTATION,
      incidents-caused: u0,
      incidents-involved: u0,
      apologies-given: u0,
      apologies-received: u0
    }
    (map-get? user-reputation { user: user })
  )
)

;; Check if user is participant in incident
(define-read-only (is-participant (incident-id uint) (user principal))
  (is-some (map-get? apology-acceptances { incident-id: incident-id, participant: user }))
)

;; Get global statistics
(define-read-only (get-global-stats)
  {
    total-incidents: (var-get total-incidents),
    total-apologies: (var-get total-apologies),
    total-resolutions: (var-get total-resolutions),
    resolution-rate: (calculate-resolution-rate)
  }
)

;; Get user incident count
(define-read-only (get-user-incident-count (user principal))
  (default-to u0 (get count (map-get? user-incident-count { user: user })))
)

;; Private Functions

;; Store participant in incident (simplified implementation)
(define-private (store-participant (participants (list 20 principal)) (incident-id uint))
  (fold store-single-participant-fold participants { incident-id: incident-id, index: u0 })
)

;; Fold helper to store participants with indexing
(define-private (store-single-participant-fold 
    (participant principal) 
    (state { incident-id: uint, index: uint }))
  (begin
    (map-set incident-participants
      { incident-id: (get incident-id state), participant-index: (get index state) }
      { participant: participant }
    )
    ;; Initialize apology acceptance map entry for participant
    (map-set apology-acceptances
      { incident-id: (get incident-id state), participant: participant }
      { accepted: false, acceptance-timestamp: u0 }
    )
    { incident-id: (get incident-id state), index: (+ (get index state) u1) }
  )
)

;; Update user incident history
(define-private (update-user-incident-history (user principal) (incident-id uint))
  (let
    (
      (current-count (default-to u0 (get count (map-get? user-incident-count { user: user }))))
    )
    (map-set user-incidents
      { user: user, index: current-count }
      { incident-id: incident-id }
    )
    (map-set user-incident-count
      { user: user }
      { count: (+ current-count u1) }
    )
  )
)

;; Apply penalty to reputation for causing incident
(define-private (apply-incident-penalty (user principal) (severity uint))
  (let
    (
      (current-rep (get-user-reputation user))
      (penalty (* INCIDENT-PENALTY severity))
      (new-score (if (> (get reputation-score current-rep) penalty)
        (- (get reputation-score current-rep) penalty)
        u0
      ))
    )
    (map-set user-reputation
      { user: user }
      (merge current-rep {
        reputation-score: new-score,
        incidents-caused: (+ (get incidents-caused current-rep) u1)
      })
    )
  )
)

;; Apply bonus for resolving incident
(define-private (apply-resolution-bonus (user principal))
  (let
    (
      (current-rep (get-user-reputation user))
    )
    (map-set user-reputation
      { user: user }
      (merge current-rep {
        reputation-score: (+ (get reputation-score current-rep) RESOLUTION-BONUS)
      })
    )
  )
)

;; Update apology statistics
(define-private (update-apology-stats (user principal) (is-giver bool))
  (let
    (
      (current-rep (get-user-reputation user))
    )
    (if is-giver
      (map-set user-reputation
        { user: user }
        (merge current-rep {
          apologies-given: (+ (get apologies-given current-rep) u1)
        })
      )
      (map-set user-reputation
        { user: user }
        (merge current-rep {
          apologies-received: (+ (get apologies-received current-rep) u1)
        })
      )
    )
  )
)

;; Calculate global resolution rate
(define-private (calculate-resolution-rate)
  (let
    (
      (total-incident-count (var-get total-incidents))
      (total-resolution-count (var-get total-resolutions))
    )
    (if (is-eq total-incident-count u0)
      u0
      (/ (* total-resolution-count u100) total-incident-count)
    )
  )
)
