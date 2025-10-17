;; Milestone-Based Payment Release Contract
;; Allows payments to be released upon completion of predefined milestones

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-already-completed (err u105))
(define-constant err-already-paid (err u106))
(define-constant err-not-approved (err u107))
(define-constant err-invalid-amount (err u108))

;; Data Variables
(define-data-var project-counter uint u0)

;; Data Maps
(define-map projects
  { project-id: uint }
  {
    client: principal,
    contractor: principal,
    total-amount: uint,
    paid-amount: uint,
    is-active: bool,
    created-at: uint
  }
)

(define-map milestones
  { project-id: uint, milestone-id: uint }
  {
    description: (string-ascii 256),
    amount: uint,
    is-completed: bool,
    is-approved: bool,
    is-paid: bool,
    completed-at: uint,
    approved-at: uint
  }
)

(define-map project-milestone-count
  { project-id: uint }
  { count: uint }
)

(define-map project-balances
  { project-id: uint }
  { balance: uint }
)

;; Read-only functions
(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

(define-read-only (get-milestone (project-id uint) (milestone-id uint))
  (map-get? milestones { project-id: project-id, milestone-id: milestone-id })
)

(define-read-only (get-project-balance (project-id uint))
  (default-to { balance: u0 } 
    (map-get? project-balances { project-id: project-id }))
)

(define-read-only (get-milestone-count (project-id uint))
  (default-to { count: u0 }
    (map-get? project-milestone-count { project-id: project-id }))
)

;; Private functions
(define-private (get-current-time)
  ;; Using block timestamp as alternative to block-height
  ;; Returns current timestamp
  burn-block-height ;; Using burn-block-height as a monotonic counter
)

;; Public functions

;; Create a new project with milestones
(define-public (create-project 
  (contractor principal)
  (milestone-descriptions (list 10 (string-ascii 256)))
  (milestone-amounts (list 10 uint)))
  
  (let
    (
      (project-id (+ (var-get project-counter) u1))
      (total (fold + milestone-amounts u0))
      (milestone-count (len milestone-descriptions))
    )
    
    ;; Validate inputs
    (asserts! (> total u0) err-invalid-amount)
    (asserts! (is-eq (len milestone-descriptions) (len milestone-amounts)) err-invalid-amount)
    
    ;; Create project
    (map-set projects
      { project-id: project-id }
      {
        client: tx-sender,
        contractor: contractor,
        total-amount: total,
        paid-amount: u0,
        is-active: true,
        created-at: (get-current-time)
      }
    )
    
    ;; Initialize project balance
    (map-set project-balances
      { project-id: project-id }
      { balance: u0 }
    )
    
    ;; Store milestone count
    (map-set project-milestone-count
      { project-id: project-id }
      { count: milestone-count }
    )
    
    ;; Create milestones
    (fold create-milestone-helper
      (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9)
      { 
        project-id: project-id, 
        descriptions: milestone-descriptions,
        amounts: milestone-amounts,
        index: u0
      }
    )
    
    (var-set project-counter project-id)
    (ok project-id)
  )
)

;; Helper for creating milestones
(define-private (create-milestone-helper 
  (milestone-id uint)
  (ctx { project-id: uint, descriptions: (list 10 (string-ascii 256)), amounts: (list 10 uint), index: uint }))
  
  (let
    (
      (desc (default-to "" (element-at (get descriptions ctx) (get index ctx))))
      (amt (default-to u0 (element-at (get amounts ctx) (get index ctx))))
    )
    (if (< (get index ctx) (len (get descriptions ctx)))
      (begin
        (map-set milestones
          { project-id: (get project-id ctx), milestone-id: milestone-id }
          {
            description: desc,
            amount: amt,
            is-completed: false,
            is-approved: false,
            is-paid: false,
            completed-at: u0,
            approved-at: u0
          }
        )
        (merge ctx { index: (+ (get index ctx) u1) })
      )
      ctx
    )
  )
)

;; Client deposits funds to project
(define-public (deposit-funds (project-id uint) (amount uint))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
      (current-balance (get balance (get-project-balance project-id)))
    )
    
    ;; Only client can deposit
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    (asserts! (get is-active project) err-not-found)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update balance
    (map-set project-balances
      { project-id: project-id }
      { balance: (+ current-balance amount) }
    )
    
    (ok true)
  )
)

;; Contractor marks milestone as completed
(define-public (complete-milestone (project-id uint) (milestone-id uint))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
      (milestone (unwrap! (get-milestone project-id milestone-id) err-not-found))
    )
    
    ;; Only contractor can mark as complete
    (asserts! (is-eq tx-sender (get contractor project)) err-unauthorized)
    (asserts! (not (get is-completed milestone)) err-already-completed)
    
    ;; Update milestone
    (map-set milestones
      { project-id: project-id, milestone-id: milestone-id }
      (merge milestone {
        is-completed: true,
        completed-at: (get-current-time)
      })
    )
    
    (ok true)
  )
)

;; Client approves completed milestone
(define-public (approve-milestone (project-id uint) (milestone-id uint))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
      (milestone (unwrap! (get-milestone project-id milestone-id) err-not-found))
    )
    
    ;; Only client can approve
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    (asserts! (get is-completed milestone) err-not-approved)
    (asserts! (not (get is-approved milestone)) err-already-completed)
    
    ;; Update milestone
    (map-set milestones
      { project-id: project-id, milestone-id: milestone-id }
      (merge milestone {
        is-approved: true,
        approved-at: (get-current-time)
      })
    )
    
    (ok true)
  )
)

;; Release payment for approved milestone
(define-public (release-payment (project-id uint) (milestone-id uint))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
      (milestone (unwrap! (get-milestone project-id milestone-id) err-not-found))
      (current-balance (get balance (get-project-balance project-id)))
      (payment-amount (get amount milestone))
    )
    
    ;; Verify conditions
    (asserts! (or (is-eq tx-sender (get client project)) 
                  (is-eq tx-sender (get contractor project))) err-unauthorized)
    (asserts! (get is-approved milestone) err-not-approved)
    (asserts! (not (get is-paid milestone)) err-already-paid)
    (asserts! (>= current-balance payment-amount) err-insufficient-funds)
    
    ;; Transfer payment to contractor
    (try! (as-contract (stx-transfer? payment-amount tx-sender (get contractor project))))
    
    ;; Update milestone
    (map-set milestones
      { project-id: project-id, milestone-id: milestone-id }
      (merge milestone { is-paid: true })
    )
    
    ;; Update project balance
    (map-set project-balances
      { project-id: project-id }
      { balance: (- current-balance payment-amount) }
    )
    
    ;; Update project paid amount
    (map-set projects
      { project-id: project-id }
      (merge project {
        paid-amount: (+ (get paid-amount project) payment-amount)
      })
    )
    
    (ok true)
  )
)

;; Client can withdraw remaining funds if project is cancelled
(define-public (withdraw-remaining (project-id uint))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
      (current-balance (get balance (get-project-balance project-id)))
    )
    
    ;; Only client can withdraw
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    (asserts! (> current-balance u0) err-insufficient-funds)
    
    ;; Transfer remaining balance to client
    (try! (as-contract (stx-transfer? current-balance tx-sender (get client project))))
    
    ;; Update balance
    (map-set project-balances
      { project-id: project-id }
      { balance: u0 }
    )
    
    ;; Deactivate project
    (map-set projects
      { project-id: project-id }
      (merge project { is-active: false })
    )
    
    (ok true)
  )
)