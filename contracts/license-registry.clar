;; Business License Registry Contract
;; Central registry for all business licenses

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-LICENSE-NOT-FOUND (err u101))
(define-constant ERR-INVALID-INPUT (err u102))
(define-constant ERR-LICENSE-EXPIRED (err u103))

;; Data Variables
(define-data-var next-license-id uint u1)
(define-data-var total-licenses uint u0)

;; Data Maps
(define-map licenses
  { license-id: uint }
  {
    business-name: (string-ascii 100),
    owner: principal,
    business-type: (string-ascii 50),
    status: (string-ascii 20),
    issue-date: uint,
    expiry-date: uint,
    fee-paid: uint,
    compliance-status: (string-ascii 20)
  }
)

(define-map owner-licenses
  { owner: principal }
  { license-ids: (list 50 uint) }
)

(define-map business-type-count
  { business-type: (string-ascii 50) }
  { count: uint }
)

;; Public Functions

;; Register a new license
(define-public (register-license
  (business-name (string-ascii 100))
  (owner principal)
  (business-type (string-ascii 50))
  (expiry-date uint)
  (fee-paid uint))
  (let
    (
      (license-id (var-get next-license-id))
      (current-block-height block-height)
    )
    ;; Input validation
    (asserts! (> (len business-name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len business-type) u0) ERR-INVALID-INPUT)
    (asserts! (> expiry-date current-block-height) ERR-INVALID-INPUT)

    ;; Create license record
    (map-set licenses
      { license-id: license-id }
      {
        business-name: business-name,
        owner: owner,
        business-type: business-type,
        status: "active",
        issue-date: current-block-height,
        expiry-date: expiry-date,
        fee-paid: fee-paid,
        compliance-status: "compliant"
      }
    )

    ;; Update owner licenses
    (update-owner-licenses owner license-id)

    ;; Update business type count
    (update-business-type-count business-type)

    ;; Update counters
    (var-set next-license-id (+ license-id u1))
    (var-set total-licenses (+ (var-get total-licenses) u1))

    (ok license-id)
  )
)

;; Update license status
(define-public (update-license-status (license-id uint) (new-status (string-ascii 20)))
  (let
    (
      (license-data (unwrap! (map-get? licenses { license-id: license-id }) ERR-LICENSE-NOT-FOUND))
    )
    ;; Only contract owner can update status
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> (len new-status) u0) ERR-INVALID-INPUT)

    (map-set licenses
      { license-id: license-id }
      (merge license-data { status: new-status })
    )

    (ok true)
  )
)

;; Update compliance status
(define-public (update-compliance-status (license-id uint) (compliance-status (string-ascii 20)))
  (let
    (
      (license-data (unwrap! (map-get? licenses { license-id: license-id }) ERR-LICENSE-NOT-FOUND))
    )
    ;; Only contract owner can update compliance
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> (len compliance-status) u0) ERR-INVALID-INPUT)

    (map-set licenses
      { license-id: license-id }
      (merge license-data { compliance-status: compliance-status })
    )

    (ok true)
  )
)

;; Renew license
(define-public (renew-license (license-id uint) (new-expiry-date uint))
  (let
    (
      (license-data (unwrap! (map-get? licenses { license-id: license-id }) ERR-LICENSE-NOT-FOUND))
    )
    ;; Only license owner or contract owner can renew
    (asserts! (or (is-eq tx-sender (get owner license-data)) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (asserts! (> new-expiry-date block-height) ERR-INVALID-INPUT)

    (map-set licenses
      { license-id: license-id }
      (merge license-data {
        expiry-date: new-expiry-date,
        status: "active"
      })
    )

    (ok true)
  )
)

;; Read-only Functions

;; Get license details
(define-read-only (get-license (license-id uint))
  (map-get? licenses { license-id: license-id })
)

;; Get licenses by owner
(define-read-only (get-owner-licenses (owner principal))
  (map-get? owner-licenses { owner: owner })
)

;; Check if license is valid
(define-read-only (is-license-valid (license-id uint))
  (match (map-get? licenses { license-id: license-id })
    license-data
      (and
        (is-eq (get status license-data) "active")
        (> (get expiry-date license-data) block-height)
      )
    false
  )
)

;; Get total licenses count
(define-read-only (get-total-licenses)
  (var-get total-licenses)
)

;; Get business type count
(define-read-only (get-business-type-count (business-type (string-ascii 50)))
  (default-to { count: u0 } (map-get? business-type-count { business-type: business-type }))
)

;; Private Functions

;; Update owner licenses list
(define-private (update-owner-licenses (owner principal) (license-id uint))
  (let
    (
      (current-licenses (default-to { license-ids: (list) } (map-get? owner-licenses { owner: owner })))
      (updated-list (unwrap-panic (as-max-len? (append (get license-ids current-licenses) license-id) u50)))
    )
    (map-set owner-licenses
      { owner: owner }
      { license-ids: updated-list }
    )
  )
)

;; Update business type count
(define-private (update-business-type-count (business-type (string-ascii 50)))
  (let
    (
      (current-count (get count (get-business-type-count business-type)))
    )
    (map-set business-type-count
      { business-type: business-type }
      { count: (+ current-count u1) }
    )
  )
)
