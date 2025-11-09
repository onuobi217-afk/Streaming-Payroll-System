;; title: stream-scheduler
;; version: 1.0.0
;; summary: Configures per-second salary streams with start/end dates and rates
;; description: Manages the configuration and lifecycle of salary streams for employees.
;;              Handles creation, modification, and querying of streaming payment schedules.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-dates (err u103))
(define-constant err-invalid-rate (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-stream-inactive (err u106))
(define-constant err-stream-not-started (err u107))

;; Seconds in a year for calculations (365 days)
(define-constant seconds-per-year u31536000)

;; Data Variables
(define-data-var total-streams uint u0)

;; Data Maps

;; Store salary stream configuration for each employee
(define-map salary-streams
    principal
    {
        stream-id: uint,
        annual-salary: uint,
        rate-per-second: uint,
        start-date: uint,
        end-date: uint,
        is-active: bool,
        total-accrued: uint,
        last-claim-time: uint,
        employer: principal
    }
)

;; Track all employees by employer
(define-map employer-employees
    { employer: principal, employee: principal }
    bool
)

;; Store stream metadata by ID
(define-map stream-metadata
    uint
    {
        employee: principal,
        created-at: uint,
        modified-at: uint
    }
)

;; Public Functions

;; Create a new salary stream for an employee
(define-public (create-stream (employee principal) (annual-salary uint) (start-date uint) (end-date uint))
    (let
        (
            (stream-id (+ (var-get total-streams) u1))
            (rate-per-second (/ annual-salary seconds-per-year))
            (current-time stacks-block-height)
        )
        ;; Validate inputs
        (asserts! (> annual-salary u0) err-invalid-rate)
        (asserts! (< start-date end-date) err-invalid-dates)
        (asserts! (is-none (map-get? salary-streams employee)) err-already-exists)
        
        ;; Create the stream
        (map-set salary-streams employee {
            stream-id: stream-id,
            annual-salary: annual-salary,
            rate-per-second: rate-per-second,
            start-date: start-date,
            end-date: end-date,
            is-active: true,
            total-accrued: u0,
            last-claim-time: start-date,
            employer: tx-sender
        })
        
        ;; Store metadata
        (map-set stream-metadata stream-id {
            employee: employee,
            created-at: start-date,
            modified-at: start-date
        })
        
        ;; Link employee to employer
        (map-set employer-employees { employer: tx-sender, employee: employee } true)
        
        ;; Increment total streams
        (var-set total-streams stream-id)
        
        (ok stream-id)
    )
)

;; Update an existing salary stream
(define-public (update-stream (employee principal) (new-annual-salary uint) (new-end-date uint))
    (let
        (
            (stream-data (unwrap! (map-get? salary-streams employee) err-not-found))
            (new-rate (/ new-annual-salary seconds-per-year))
            (current-time stacks-block-height)
        )
        ;; Only employer can update
        (asserts! (is-eq tx-sender (get employer stream-data)) err-unauthorized)
        
        ;; Validate new values
        (asserts! (> new-annual-salary u0) err-invalid-rate)
        (asserts! (> new-end-date (get start-date stream-data)) err-invalid-dates)
        
        ;; Calculate accrued amount before update
        (let ((accrued (calculate-accrued-internal employee)))
            ;; Update the stream
            (map-set salary-streams employee (merge stream-data {
                annual-salary: new-annual-salary,
                rate-per-second: new-rate,
                end-date: new-end-date,
                total-accrued: accrued
            }))
            
            ;; Update metadata
            (map-set stream-metadata (get stream-id stream-data) (merge 
                (unwrap-panic (map-get? stream-metadata (get stream-id stream-data)))
                { modified-at: current-time }
            ))
            
            (ok true)
        )
    )
)

;; Deactivate a salary stream
(define-public (deactivate-stream (employee principal))
    (let
        (
            (stream-data (unwrap! (map-get? salary-streams employee) err-not-found))
        )
        ;; Only employer can deactivate
        (asserts! (is-eq tx-sender (get employer stream-data)) err-unauthorized)
        (asserts! (get is-active stream-data) err-stream-inactive)
        
        ;; Calculate final accrued amount
        (let ((final-accrued (calculate-accrued-internal employee)))
            (map-set salary-streams employee (merge stream-data {
                is-active: false,
                total-accrued: final-accrued
            }))
            (ok true)
        )
    )
)

;; Reactivate a salary stream
(define-public (reactivate-stream (employee principal))
    (let
        (
            (stream-data (unwrap! (map-get? salary-streams employee) err-not-found))
            (current-time stacks-block-height)
        )
        ;; Only employer can reactivate
        (asserts! (is-eq tx-sender (get employer stream-data)) err-unauthorized)
        (asserts! (not (get is-active stream-data)) err-already-exists)
        (asserts! (< current-time (get end-date stream-data)) err-invalid-dates)
        
        (map-set salary-streams employee (merge stream-data {
            is-active: true,
            last-claim-time: current-time
        }))
        (ok true)
    )
)

;; Update last claim time (called by withdrawal vault)
(define-public (update-claim-time (employee principal) (claim-time uint))
    (let
        (
            (stream-data (unwrap! (map-get? salary-streams employee) err-not-found))
        )
        (map-set salary-streams employee (merge stream-data {
            last-claim-time: claim-time,
            total-accrued: u0
        }))
        (ok true)
    )
)

;; Read-Only Functions

;; Get stream details for an employee
(define-read-only (get-stream (employee principal))
    (ok (map-get? salary-streams employee))
)

;; Get stream metadata by ID
(define-read-only (get-stream-metadata (stream-id uint))
    (ok (map-get? stream-metadata stream-id))
)

;; Check if employee has active stream
(define-read-only (is-stream-active (employee principal))
    (match (map-get? salary-streams employee)
        stream-data (ok (get is-active stream-data))
        (ok false)
    )
)

;; Calculate currently accrued salary for an employee
(define-read-only (calculate-accrued (employee principal))
    (ok (calculate-accrued-internal employee))
)

;; Get total number of streams created
(define-read-only (get-total-streams)
    (ok (var-get total-streams))
)

;; Check if an address is linked to an employer
(define-read-only (is-employer-employee (employer principal) (employee principal))
    (ok (default-to false (map-get? employer-employees { employer: employer, employee: employee })))
)

;; Private Functions

;; Internal function to calculate accrued salary
(define-private (calculate-accrued-internal (employee principal))
    (match (map-get? salary-streams employee)
        stream-data
            (if (get is-active stream-data)
                (let
                    (
                        (current-time stacks-block-height)
                        (start (get start-date stream-data))
                        (end (get end-date stream-data))
                        (last-claim (get last-claim-time stream-data))
                        (rate (get rate-per-second stream-data))
                    )
                    ;; Check if stream has started
                    (if (< current-time start)
                        u0
                        ;; Calculate time elapsed since last claim
                        (let
                            (
                                (effective-current (if (> current-time end) end current-time))
                                (time-elapsed (- effective-current last-claim))
                            )
                            ;; Calculate accrued amount
                            (+ (get total-accrued stream-data) (* time-elapsed rate))
                        )
                    )
                )
                ;; If inactive, return stored total
                (get total-accrued stream-data)
            )
        ;; No stream found
        u0
    )
)

