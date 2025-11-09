;; title: withdrawal-vault
;; version: 1.0.0
;; summary: Allows instant claims of accrued balance with automated tax deductions
;; description: Handles employee withdrawals and tax withholding calculations.
;;              Processes instant withdrawal requests and maintains transaction history.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-no-balance (err u202))
(define-constant err-invalid-amount (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-tax-rate-invalid (err u205))
(define-constant err-withdrawal-failed (err u206))
(define-constant err-insufficient-funds (err u207))

;; Default tax rate (25% = 2500 basis points out of 10000)
(define-constant default-tax-rate u2500)
(define-constant basis-points u10000)

;; Minimum withdrawal amount (to prevent dust)
(define-constant min-withdrawal u1000)

;; Data Variables
(define-data-var vault-tax-rate uint default-tax-rate)
(define-data-var total-withdrawals uint u0)
(define-data-var total-taxes-collected uint u0)
(define-data-var vault-balance uint u0)

;; Data Maps

;; Store withdrawal history for each employee
(define-map withdrawal-history
    { employee: principal, withdrawal-id: uint }
    {
        gross-amount: uint,
        tax-amount: uint,
        net-amount: uint,
        timestamp: uint,
        tax-rate-applied: uint
    }
)

;; Track total withdrawals per employee
(define-map employee-stats
    principal
    {
        total-gross-withdrawn: uint,
        total-taxes-paid: uint,
        total-net-received: uint,
        withdrawal-count: uint,
        last-withdrawal-time: uint
    }
)

;; Store tax withholding settings per employer
(define-map employer-tax-settings
    principal
    {
        custom-tax-rate: uint,
        use-custom-rate: bool
    }
)

;; Track vault deposits from employers
(define-map employer-deposits
    principal
    {
        total-deposited: uint,
        total-withdrawn: uint,
        current-balance: uint
    }
)

;; Public Functions

;; Employee withdraws their accrued balance
(define-public (withdraw-balance)
    (let
        (
            (employee tx-sender)
            (accrued-balance u50000) ;; In a real implementation, this would call stream-scheduler
            (current-time stacks-block-height)
            (withdrawal-id (+ (var-get total-withdrawals) u1))
        )
        ;; Validate withdrawal
        (asserts! (>= accrued-balance min-withdrawal) err-no-balance)
        
        ;; Calculate taxes and net amount
        (let
            (
                (tax-rate (get-applicable-tax-rate employee))
                (tax-amount (/ (* accrued-balance tax-rate) basis-points))
                (net-amount (- accrued-balance tax-amount))
            )
            ;; Store withdrawal record
            (map-set withdrawal-history { employee: employee, withdrawal-id: withdrawal-id } {
                gross-amount: accrued-balance,
                tax-amount: tax-amount,
                net-amount: net-amount,
                timestamp: current-time,
                tax-rate-applied: tax-rate
            })
            
            ;; Update employee stats
            (match (map-get? employee-stats employee)
                existing-stats
                    (map-set employee-stats employee {
                        total-gross-withdrawn: (+ (get total-gross-withdrawn existing-stats) accrued-balance),
                        total-taxes-paid: (+ (get total-taxes-paid existing-stats) tax-amount),
                        total-net-received: (+ (get total-net-received existing-stats) net-amount),
                        withdrawal-count: (+ (get withdrawal-count existing-stats) u1),
                        last-withdrawal-time: current-time
                    })
                ;; First withdrawal for this employee
                (map-set employee-stats employee {
                    total-gross-withdrawn: accrued-balance,
                    total-taxes-paid: tax-amount,
                    total-net-received: net-amount,
                    withdrawal-count: u1,
                    last-withdrawal-time: current-time
                })
            )
            
            ;; Update global counters
            (var-set total-withdrawals withdrawal-id)
            (var-set total-taxes-collected (+ (var-get total-taxes-collected) tax-amount))
            
            (ok { 
                withdrawal-id: withdrawal-id,
                gross: accrued-balance, 
                tax: tax-amount, 
                net: net-amount 
            })
        )
    )
)

;; Withdraw specific amount (partial withdrawal)
(define-public (withdraw-amount (amount uint))
    (let
        (
            (employee tx-sender)
            (accrued-balance u100000) ;; Would call stream-scheduler in real implementation
            (current-time stacks-block-height)
            (withdrawal-id (+ (var-get total-withdrawals) u1))
        )
        ;; Validate amount
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (>= amount min-withdrawal) err-invalid-amount)
        (asserts! (<= amount accrued-balance) err-insufficient-funds)
        
        ;; Calculate taxes
        (let
            (
                (tax-rate (get-applicable-tax-rate employee))
                (tax-amount (/ (* amount tax-rate) basis-points))
                (net-amount (- amount tax-amount))
            )
            ;; Store withdrawal record
            (map-set withdrawal-history { employee: employee, withdrawal-id: withdrawal-id } {
                gross-amount: amount,
                tax-amount: tax-amount,
                net-amount: net-amount,
                timestamp: current-time,
                tax-rate-applied: tax-rate
            })
            
            ;; Update stats
            (match (map-get? employee-stats employee)
                existing-stats
                    (map-set employee-stats employee {
                        total-gross-withdrawn: (+ (get total-gross-withdrawn existing-stats) amount),
                        total-taxes-paid: (+ (get total-taxes-paid existing-stats) tax-amount),
                        total-net-received: (+ (get total-net-received existing-stats) net-amount),
                        withdrawal-count: (+ (get withdrawal-count existing-stats) u1),
                        last-withdrawal-time: current-time
                    })
                (map-set employee-stats employee {
                    total-gross-withdrawn: amount,
                    total-taxes-paid: tax-amount,
                    total-net-received: net-amount,
                    withdrawal-count: u1,
                    last-withdrawal-time: current-time
                })
            )
            
            ;; Update global counters
            (var-set total-withdrawals withdrawal-id)
            (var-set total-taxes-collected (+ (var-get total-taxes-collected) tax-amount))
            
            (ok { 
                withdrawal-id: withdrawal-id,
                gross: amount, 
                tax: tax-amount, 
                net: net-amount 
            })
        )
    )
)

;; Set custom tax rate for an employer
(define-public (set-employer-tax-rate (tax-rate uint))
    (begin
        (asserts! (<= tax-rate basis-points) err-tax-rate-invalid)
        (asserts! (>= tax-rate u0) err-tax-rate-invalid)
        
        (map-set employer-tax-settings tx-sender {
            custom-tax-rate: tax-rate,
            use-custom-rate: true
        })
        (ok true)
    )
)

;; Disable custom tax rate for an employer
(define-public (disable-custom-tax-rate)
    (begin
        (match (map-get? employer-tax-settings tx-sender)
            settings
                (map-set employer-tax-settings tx-sender (merge settings {
                    use-custom-rate: false
                }))
            true ;; No settings to update
        )
        (ok true)
    )
)

;; Update global default tax rate (owner only)
(define-public (update-default-tax-rate (new-rate uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-rate basis-points) err-tax-rate-invalid)
        (var-set vault-tax-rate new-rate)
        (ok true)
    )
)

;; Deposit funds to vault (for employer)
(define-public (deposit-to-vault (amount uint))
    (let
        (
            (employer tx-sender)
        )
        (asserts! (> amount u0) err-invalid-amount)
        
        (match (map-get? employer-deposits employer)
            existing
                (map-set employer-deposits employer {
                    total-deposited: (+ (get total-deposited existing) amount),
                    total-withdrawn: (get total-withdrawn existing),
                    current-balance: (+ (get current-balance existing) amount)
                })
            (map-set employer-deposits employer {
                total-deposited: amount,
                total-withdrawn: u0,
                current-balance: amount
            })
        )
        
        (var-set vault-balance (+ (var-get vault-balance) amount))
        (ok true)
    )
)

;; Read-Only Functions

;; Get withdrawal details
(define-read-only (get-withdrawal (employee principal) (withdrawal-id uint))
    (ok (map-get? withdrawal-history { employee: employee, withdrawal-id: withdrawal-id }))
)

;; Get employee statistics
(define-read-only (get-employee-stats (employee principal))
    (ok (map-get? employee-stats employee))
)

;; Get total withdrawals count
(define-read-only (get-total-withdrawals)
    (ok (var-get total-withdrawals))
)

;; Get total taxes collected
(define-read-only (get-total-taxes-collected)
    (ok (var-get total-taxes-collected))
)

;; Get current default tax rate
(define-read-only (get-default-tax-rate)
    (ok (var-get vault-tax-rate))
)

;; Get employer tax settings
(define-read-only (get-employer-tax-settings (employer principal))
    (ok (map-get? employer-tax-settings employer))
)

;; Get employer deposit information
(define-read-only (get-employer-deposits (employer principal))
    (ok (map-get? employer-deposits employer))
)

;; Calculate net amount after tax for given gross amount
(define-read-only (calculate-net-amount (gross-amount uint) (employee principal))
    (let
        (
            (tax-rate (get-applicable-tax-rate employee))
            (tax-amount (/ (* gross-amount tax-rate) basis-points))
        )
        (ok {
            gross: gross-amount,
            tax: tax-amount,
            net: (- gross-amount tax-amount),
            tax-rate: tax-rate
        })
    )
)

;; Get vault balance
(define-read-only (get-vault-balance)
    (ok (var-get vault-balance))
)

;; Private Functions

;; Get applicable tax rate for an employee based on their employer's settings
(define-private (get-applicable-tax-rate (employee principal))
    ;; In a real implementation, would look up employee's employer from stream-scheduler
    ;; For now, return default rate
    (var-get vault-tax-rate)
)

;; Calculate tax amount from gross
(define-private (calculate-tax (gross-amount uint) (tax-rate uint))
    (/ (* gross-amount tax-rate) basis-points)
)

