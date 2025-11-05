;; discount-triggered-enrollment-bot
;; Auto-enrolls whenever a course hits 92% off

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-course (err u201))
(define-constant err-invalid-price (err u202))
(define-constant err-course-not-found (err u203))
(define-constant err-already-enrolled (err u204))
(define-constant err-insufficient-budget (err u205))
(define-constant err-auto-enroll-disabled (err u206))
(define-constant err-discount-too-low (err u207))
(define-constant err-invalid-user (err u208))

;; Discount and price constants
(define-constant discount-threshold u92) ;; 92% discount required
(define-constant price-scale u100) ;; Scale for percentage calculations
(define-constant max-discount u100)
(define-constant min-price u1)

;; Data Variables
(define-data-var total-courses uint u0)
(define-data-var total-auto-enrollments uint u0)
(define-data-var total-discount-events uint u0)

;; Data Maps
(define-map course-listings
    { course-id: uint }
    {
        course-name: (string-ascii 100),
        original-price: uint,
        current-price: uint,
        current-discount: uint,
        provider: principal,
        active: bool,
        enrollment-count: uint,
        last-price-update: uint
    }
)

(define-map user-preferences
    { user: principal }
    {
        auto-enroll-enabled: bool,
        max-budget: uint,
        spent-amount: uint,
        min-discount-threshold: uint,
        total-enrollments: uint,
        last-enrollment: uint
    }
)

(define-map auto-enrollments
    { user: principal, course-id: uint }
    {
        enrolled-at: uint,
        price-paid: uint,
        discount-received: uint,
        triggered-by-bot: bool
    }
)

(define-map discount-events
    { event-id: uint }
    {
        course-id: uint,
        old-price: uint,
        new-price: uint,
        discount-percentage: uint,
        timestamp: uint,
        enrollments-triggered: uint
    }
)

(define-map user-watchlist
    { user: principal, course-id: uint }
    {
        added-at: uint,
        max-price-willing: uint,
        notified: bool
    }
)

;; Read-only functions

(define-read-only (get-course-listing (course-id uint))
    (map-get? course-listings { course-id: course-id })
)

(define-read-only (get-user-preferences (user principal))
    (default-to
        { 
            auto-enroll-enabled: false, 
            max-budget: u0, 
            spent-amount: u0, 
            min-discount-threshold: discount-threshold,
            total-enrollments: u0,
            last-enrollment: u0
        }
        (map-get? user-preferences { user: user })
    )
)

(define-read-only (get-auto-enrollment (user principal) (course-id uint))
    (map-get? auto-enrollments { user: user, course-id: course-id })
)

(define-read-only (get-discount-event (event-id uint))
    (map-get? discount-events { event-id: event-id })
)

(define-read-only (get-watchlist-item (user principal) (course-id uint))
    (map-get? user-watchlist { user: user, course-id: course-id })
)

(define-read-only (get-total-courses)
    (var-get total-courses)
)

(define-read-only (get-total-auto-enrollments)
    (var-get total-auto-enrollments)
)

(define-read-only (get-total-discount-events)
    (var-get total-discount-events)
)

(define-read-only (calculate-discount-percentage (original-price uint) (current-price uint))
    (if (is-eq original-price u0)
        u0
        (let
            (
                (price-difference (- original-price current-price))
                (discount-percent (/ (* price-difference price-scale) original-price))
            )
            discount-percent
        )
    )
)

(define-read-only (is-discount-eligible (course-id uint) (user principal))
    (let
        (
            (course (unwrap! (get-course-listing course-id) (err false)))
            (prefs (get-user-preferences user))
        )
        (ok (and
            (get active course)
            (get auto-enroll-enabled prefs)
            (>= (get current-discount course) (get min-discount-threshold prefs))
            (<= (get current-price course) (- (get max-budget prefs) (get spent-amount prefs)))
        ))
    )
)

(define-read-only (get-available-budget (user principal))
    (let
        (
            (prefs (get-user-preferences user))
        )
        (if (>= (get spent-amount prefs) (get max-budget prefs))
            u0
            (- (get max-budget prefs) (get spent-amount prefs))
        )
    )
)

;; Public functions

(define-public (create-course-listing 
    (course-name (string-ascii 100)) 
    (original-price uint))
    (let
        (
            (new-course-id (+ (var-get total-courses) u1))
        )
        (asserts! (>= original-price min-price) err-invalid-price)
        (map-set course-listings
            { course-id: new-course-id }
            {
                course-name: course-name,
                original-price: original-price,
                current-price: original-price,
                current-discount: u0,
                provider: tx-sender,
                active: true,
                enrollment-count: u0,
                last-price-update: stacks-block-height
            }
        )
        (var-set total-courses new-course-id)
        (ok new-course-id)
    )
)

(define-public (update-course-price (course-id uint) (new-price uint))
    (let
        (
            (course (unwrap! (get-course-listing course-id) err-course-not-found))
            (new-discount (calculate-discount-percentage (get original-price course) new-price))
        )
        (asserts! (is-eq tx-sender (get provider course)) err-owner-only)
        (asserts! (>= new-price min-price) err-invalid-price)
        (asserts! (get active course) err-invalid-course)
        
        ;; Update course price
        (map-set course-listings
            { course-id: course-id }
            (merge course {
                current-price: new-price,
                current-discount: new-discount,
                last-price-update: stacks-block-height
            })
        )
        
        ;; Record discount event if significant
        (if (>= new-discount discount-threshold)
            (record-discount-event course-id (get current-price course) new-price new-discount)
            (ok true)
        )
    )
)

(define-public (set-user-preferences 
    (auto-enroll bool) 
    (budget uint) 
    (min-discount uint))
    (let
        (
            (current-prefs (get-user-preferences tx-sender))
        )
        (asserts! (<= min-discount max-discount) err-invalid-price)
        (map-set user-preferences
            { user: tx-sender }
            (merge current-prefs {
                auto-enroll-enabled: auto-enroll,
                max-budget: budget,
                min-discount-threshold: min-discount
            })
        )
        (ok true)
    )
)

(define-public (trigger-auto-enrollment (course-id uint) (user principal))
    (let
        (
            (course (unwrap! (get-course-listing course-id) err-course-not-found))
            (prefs (get-user-preferences user))
            (existing-enrollment (get-auto-enrollment user course-id))
        )
        (asserts! (get active course) err-invalid-course)
        (asserts! (get auto-enroll-enabled prefs) err-auto-enroll-disabled)
        (asserts! (is-none existing-enrollment) err-already-enrolled)
        (asserts! (>= (get current-discount course) (get min-discount-threshold prefs)) err-discount-too-low)
        (asserts! (<= (get current-price course) (- (get max-budget prefs) (get spent-amount prefs))) err-insufficient-budget)
        
        ;; Record enrollment
        (map-set auto-enrollments
            { user: user, course-id: course-id }
            {
                enrolled-at: stacks-block-height,
                price-paid: (get current-price course),
                discount-received: (get current-discount course),
                triggered-by-bot: true
            }
        )
        
        ;; Update user preferences
        (map-set user-preferences
            { user: user }
            (merge prefs {
                spent-amount: (+ (get spent-amount prefs) (get current-price course)),
                total-enrollments: (+ (get total-enrollments prefs) u1),
                last-enrollment: stacks-block-height
            })
        )
        
        ;; Update course enrollment count
        (map-set course-listings
            { course-id: course-id }
            (merge course { enrollment-count: (+ (get enrollment-count course) u1) })
        )
        
        (var-set total-auto-enrollments (+ (var-get total-auto-enrollments) u1))
        (ok true)
    )
)

(define-public (add-to-watchlist (course-id uint) (max-price uint))
    (let
        (
            (course (unwrap! (get-course-listing course-id) err-course-not-found))
        )
        (asserts! (get active course) err-invalid-course)
        (map-set user-watchlist
            { user: tx-sender, course-id: course-id }
            {
                added-at: stacks-block-height,
                max-price-willing: max-price,
                notified: false
            }
        )
        (ok true)
    )
)

(define-public (remove-from-watchlist (course-id uint))
    (ok (map-delete user-watchlist { user: tx-sender, course-id: course-id }))
)

(define-public (deactivate-course (course-id uint))
    (let
        (
            (course (unwrap! (get-course-listing course-id) err-course-not-found))
        )
        (asserts! (is-eq tx-sender (get provider course)) err-owner-only)
        (map-set course-listings
            { course-id: course-id }
            (merge course { active: false })
        )
        (ok true)
    )
)

;; Private functions

(define-private (record-discount-event 
    (course-id uint) 
    (old-price uint) 
    (new-price uint) 
    (discount-percent uint))
    (let
        (
            (new-event-id (+ (var-get total-discount-events) u1))
        )
        (map-set discount-events
            { event-id: new-event-id }
            {
                course-id: course-id,
                old-price: old-price,
                new-price: new-price,
                discount-percentage: discount-percent,
                timestamp: stacks-block-height,
                enrollments-triggered: u0
            }
        )
        (var-set total-discount-events new-event-id)
        (ok true)
    )
)

