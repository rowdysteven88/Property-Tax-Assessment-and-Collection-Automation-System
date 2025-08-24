;; Property Registry Contract
;; Manages property records and ownership information

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROPERTY-NOT-FOUND (err u101))
(define-constant ERR-PROPERTY-EXISTS (err u102))
(define-constant ERR-INVALID-INPUT (err u103))

;; Data Variables
(define-data-var next-property-id uint u1)

;; Data Maps
(define-map properties
  { property-id: uint }
  {
    address: (string-ascii 100),
    owner: principal,
    property-type: (string-ascii 20),
    square-footage: uint,
    year-built: uint,
    bedrooms: uint,
    bathrooms: uint,
    lot-size: uint,
    registered-date: uint,
    last-updated: uint
  }
)

(define-map property-by-address
  { address: (string-ascii 100) }
  { property-id: uint }
)

(define-map owner-properties
  { owner: principal }
  { property-ids: (list 100 uint) }
)

;; Read-only functions
(define-read-only (get-property (property-id uint))
  (map-get? properties { property-id: property-id })
)

(define-read-only (get-property-by-address (address (string-ascii 100)))
  (match (map-get? property-by-address { address: address })
    property-data (get-property (get property-id property-data))
    none
  )
)

(define-read-only (get-owner-properties (owner principal))
  (default-to
    (list)
    (get property-ids (map-get? owner-properties { owner: owner }))
  )
)

(define-read-only (get-next-property-id)
  (var-get next-property-id)
)

;; Public functions
(define-public (register-property
  (address (string-ascii 100))
  (owner principal)
  (property-type (string-ascii 20))
  (square-footage uint)
  (year-built uint)
  (bedrooms uint)
  (bathrooms uint)
  (lot-size uint)
)
  (let
    (
      (property-id (var-get next-property-id))
      (current-block-height block-height)
    )
    ;; Validate inputs
    (asserts! (> (len address) u0) ERR-INVALID-INPUT)
    (asserts! (> square-footage u0) ERR-INVALID-INPUT)
    (asserts! (> year-built u1800) ERR-INVALID-INPUT)
    (asserts! (< year-built u2100) ERR-INVALID-INPUT)

    ;; Check if property already exists
    (asserts! (is-none (map-get? property-by-address { address: address })) ERR-PROPERTY-EXISTS)

    ;; Register property
    (map-set properties
      { property-id: property-id }
      {
        address: address,
        owner: owner,
        property-type: property-type,
        square-footage: square-footage,
        year-built: year-built,
        bedrooms: bedrooms,
        bathrooms: bathrooms,
        lot-size: lot-size,
        registered-date: current-block-height,
        last-updated: current-block-height
      }
    )

    ;; Map address to property ID
    (map-set property-by-address
      { address: address }
      { property-id: property-id }
    )

    ;; Update owner's property list
    (let
      (
        (current-properties (get-owner-properties owner))
        (updated-properties (unwrap! (as-max-len? (append current-properties property-id) u100) ERR-INVALID-INPUT))
      )
      (map-set owner-properties
        { owner: owner }
        { property-ids: updated-properties }
      )
    )

    ;; Increment next property ID
    (var-set next-property-id (+ property-id u1))

    (ok property-id)
  )
)

(define-public (update-property-owner (property-id uint) (new-owner principal))
  (let
    (
      (property-data (unwrap! (get-property property-id) ERR-PROPERTY-NOT-FOUND))
      (current-owner (get owner property-data))
    )
    ;; Only current owner can transfer
    (asserts! (is-eq tx-sender current-owner) ERR-NOT-AUTHORIZED)

    ;; Update property owner
    (map-set properties
      { property-id: property-id }
      (merge property-data {
        owner: new-owner,
        last-updated: block-height
      })
    )

    ;; Remove from old owner's list
    (let
      (
        (old-owner-properties (get-owner-properties current-owner))
        (filtered-properties (filter remove-property-id old-owner-properties))
      )
      (map-set owner-properties
        { owner: current-owner }
        { property-ids: filtered-properties }
      )
    )

    ;; Add to new owner's list
    (let
      (
        (new-owner-properties (get-owner-properties new-owner))
        (updated-properties (unwrap! (as-max-len? (append new-owner-properties property-id) u100) ERR-INVALID-INPUT))
      )
      (map-set owner-properties
        { owner: new-owner }
        { property-ids: updated-properties }
      )
    )

    (ok true)
  )
)

;; Private functions
(define-private (remove-property-id (id uint))
  (not (is-eq id (var-get next-property-id)))
)
