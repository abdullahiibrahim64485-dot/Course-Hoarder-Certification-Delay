;; syllabus-skim-detector
;; Confirms completion of 3% of material with 97% confidence

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-course (err u101))
(define-constant err-invalid-progress (err u102))
(define-constant err-course-not-found (err u103))
(define-constant err-user-not-enrolled (err u104))
(define-constant err-already-enrolled (err u105))
(define-constant err-invalid-confidence (err u106))
(define-constant err-threshold-not-met (err u107))

;; Minimum thresholds
(define-constant min-progress-percentage u3)
(define-constant min-confidence-score u97)
(define-constant max-confidence-score u100)
(define-constant progress-scale u10000) ;; Scale for precise percentage calculations

;; Data Variables
(define-data-var total-courses uint u0)
(define-data-var total-enrollments uint u0)
(define-data-var total-completions uint u0)

;; Data Maps
(define-map courses
    { course-id: uint }
    {
        course-name: (string-ascii 100),
        total-modules: uint,
        creator: principal,
        active: bool,
        enrolled-count: uint,
        completion-count: uint
    }
)

(define-map user-enrollments
    { user: principal, course-id: uint }
    {
        enrolled-at: uint,
        modules-completed: uint,
        last-activity: uint,
        progress-percentage: uint,
        confidence-score: uint,
        completed: bool
    }
)

(define-map user-statistics
    { user: principal }
    {
        total-enrolled: uint,
        total-completed: uint,
        total-modules-done: uint,
        last-enrollment: uint
    }
)

(define-map course-modules
    { course-id: uint, module-id: uint }
    {
        module-name: (string-ascii 80),
        completion-time-estimate: uint,
        required: bool
    }
)

(define-map module-completions
    { user: principal, course-id: uint, module-id: uint }
    {
        completed-at: uint,
        interaction-count: uint,
        time-spent: uint
    }
)

;; Read-only functions

(define-read-only (get-course (course-id uint))
    (map-get? courses { course-id: course-id })
)

(define-read-only (get-user-enrollment (user principal) (course-id uint))
    (map-get? user-enrollments { user: user, course-id: course-id })
)

(define-read-only (get-user-statistics (user principal))
    (default-to
        { total-enrolled: u0, total-completed: u0, total-modules-done: u0, last-enrollment: u0 }
        (map-get? user-statistics { user: user })
    )
)

(define-read-only (get-module-completion (user principal) (course-id uint) (module-id uint))
    (map-get? module-completions { user: user, course-id: course-id, module-id: module-id })
)

(define-read-only (get-total-courses)
    (var-get total-courses)
)

(define-read-only (get-total-enrollments)
    (var-get total-enrollments)
)

(define-read-only (get-total-completions)
    (var-get total-completions)
)

(define-read-only (calculate-progress-percentage (modules-completed uint) (total-modules uint))
    (if (is-eq total-modules u0)
        u0
        (/ (* modules-completed progress-scale) total-modules)
    )
)

(define-read-only (has-met-threshold (user principal) (course-id uint))
    (match (get-user-enrollment user course-id)
        enrollment
        (and
            (>= (get progress-percentage enrollment) (* min-progress-percentage u100))
            (>= (get confidence-score enrollment) min-confidence-score)
        )
        false
    )
)

(define-read-only (get-course-completion-rate (course-id uint))
    (match (get-course course-id)
        course
        (if (is-eq (get enrolled-count course) u0)
            u0
            (/ (* (get completion-count course) progress-scale) (get enrolled-count course))
        )
        u0
    )
)

;; Public functions

(define-public (create-course (course-name (string-ascii 100)) (total-modules uint))
    (let
        (
            (new-course-id (+ (var-get total-courses) u1))
        )
        (asserts! (> total-modules u0) err-invalid-course)
        (map-set courses
            { course-id: new-course-id }
            {
                course-name: course-name,
                total-modules: total-modules,
                creator: tx-sender,
                active: true,
                enrolled-count: u0,
                completion-count: u0
            }
        )
        (var-set total-courses new-course-id)
        (ok new-course-id)
    )
)

(define-public (enroll-in-course (course-id uint))
    (let
        (
            (course (unwrap! (get-course course-id) err-course-not-found))
            (existing-enrollment (get-user-enrollment tx-sender course-id))
        )
        (asserts! (get active course) err-invalid-course)
        (asserts! (is-none existing-enrollment) err-already-enrolled)
        
        (map-set user-enrollments
            { user: tx-sender, course-id: course-id }
            {
                enrolled-at: stacks-block-height,
                modules-completed: u0,
                last-activity: stacks-block-height,
                progress-percentage: u0,
                confidence-score: u0,
                completed: false
            }
        )
        
        (map-set courses
            { course-id: course-id }
            (merge course { enrolled-count: (+ (get enrolled-count course) u1) })
        )
        
        (update-user-stats-enrollment tx-sender)
        (var-set total-enrollments (+ (var-get total-enrollments) u1))
        (ok true)
    )
)

(define-public (record-module-completion 
    (course-id uint) 
    (module-id uint) 
    (time-spent uint) 
    (interaction-count uint))
    (let
        (
            (course (unwrap! (get-course course-id) err-course-not-found))
            (enrollment (unwrap! (get-user-enrollment tx-sender course-id) err-user-not-enrolled))
            (existing-completion (get-module-completion tx-sender course-id module-id))
        )
        (asserts! (get active course) err-invalid-course)
        (asserts! (< module-id (get total-modules course)) err-invalid-progress)
        
        ;; Only count if module not already completed
        (if (is-none existing-completion)
            (begin
                (map-set module-completions
                    { user: tx-sender, course-id: course-id, module-id: module-id }
                    {
                        completed-at: stacks-block-height,
                        interaction-count: interaction-count,
                        time-spent: time-spent
                    }
                )
                
                (let
                    (
                        (new-modules-completed (+ (get modules-completed enrollment) u1))
                        (new-progress (calculate-progress-percentage 
                            new-modules-completed 
                            (get total-modules course)))
                        (new-confidence (calculate-confidence-score 
                            interaction-count 
                            time-spent 
                            new-modules-completed))
                    )
                    (map-set user-enrollments
                        { user: tx-sender, course-id: course-id }
                        (merge enrollment {
                            modules-completed: new-modules-completed,
                            last-activity: stacks-block-height,
                            progress-percentage: new-progress,
                            confidence-score: new-confidence
                        })
                    )
                    (ok true)
                )
            )
            (ok false)
        )
    )
)

(define-public (verify-completion (user principal) (course-id uint))
    (let
        (
            (enrollment (unwrap! (get-user-enrollment user course-id) err-user-not-enrolled))
            (course (unwrap! (get-course course-id) err-course-not-found))
        )
        (asserts! (not (get completed enrollment)) err-invalid-progress)
        (asserts! 
            (>= (get progress-percentage enrollment) (* min-progress-percentage u100)) 
            err-threshold-not-met)
        (asserts! 
            (>= (get confidence-score enrollment) min-confidence-score) 
            err-invalid-confidence)
        
        (map-set user-enrollments
            { user: user, course-id: course-id }
            (merge enrollment { completed: true })
        )
        
        (map-set courses
            { course-id: course-id }
            (merge course { completion-count: (+ (get completion-count course) u1) })
        )
        
        (update-user-stats-completion user)
        (var-set total-completions (+ (var-get total-completions) u1))
        (ok true)
    )
)

(define-public (deactivate-course (course-id uint))
    (let
        (
            (course (unwrap! (get-course course-id) err-course-not-found))
        )
        (asserts! (is-eq tx-sender (get creator course)) err-owner-only)
        (map-set courses
            { course-id: course-id }
            (merge course { active: false })
        )
        (ok true)
    )
)

;; Private functions

(define-private (calculate-confidence-score 
    (interaction-count uint) 
    (time-spent uint) 
    (modules-completed uint))
    (let
        (
            ;; Base confidence from interactions (max 40 points)
            (interaction-score (if (>= interaction-count u10)
                u40
                (* interaction-count u4)))
            
            ;; Time-based confidence (max 30 points)
            (time-score (if (>= time-spent u300)
                u30
                (/ time-spent u10)))
            
            ;; Module completion confidence (max 30 points)
            (completion-score (if (>= modules-completed u5)
                u30
                (* modules-completed u6)))
            
            (total-score (+ interaction-score (+ time-score completion-score)))
        )
        (if (> total-score max-confidence-score)
            max-confidence-score
            total-score
        )
    )
)

(define-private (update-user-stats-enrollment (user principal))
    (let
        (
            (stats (get-user-statistics user))
        )
        (map-set user-statistics
            { user: user }
            (merge stats {
                total-enrolled: (+ (get total-enrolled stats) u1),
                last-enrollment: stacks-block-height
            })
        )
    )
)

(define-private (update-user-stats-completion (user principal))
    (let
        (
            (stats (get-user-statistics user))
        )
        (map-set user-statistics
            { user: user }
            (merge stats {
                total-completed: (+ (get total-completed stats) u1),
                total-modules-done: (+ (get total-modules-done stats) u1)
            })
        )
    )
)

