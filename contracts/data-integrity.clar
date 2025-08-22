;; Data Integrity Contract
;; Ensures research data reproducibility and detects academic misconduct

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u500))
(define-constant ERR-DATA-NOT-FOUND (err u501))
(define-constant ERR-INVALID-HASH (err u502))
(define-constant ERR-PLAGIARISM-DETECTED (err u503))
(define-constant ERR-ALREADY-REPORTED (err u504))

;; Data Variables
(define-data-var next-dataset-id uint u1)
(define-data-var next-report-id uint u1)
(define-data-var similarity-threshold uint u80) ;; 80% similarity threshold

;; Data Maps
(define-map research-datasets
  { dataset-id: uint }
  {
    paper-id: uint,
    data-hash: (string-ascii 64),
    metadata-hash: (string-ascii 64),
    storage-location: (string-ascii 200),
    access-level: (string-ascii 20),
    upload-date: uint,
    last-verified: uint,
    is-reproducible: bool
  }
)

(define-map data-verification
  { dataset-id: uint }
  {
    verifier: principal,
    verification-date: uint,
    verification-status: (string-ascii 20),
    reproducibility-score: uint,
    verification-notes: (string-ascii 500)
  }
)

(define-map plagiarism-reports
  { report-id: uint }
  {
    reported-paper: uint,
    source-paper: uint,
    reporter: principal,
    similarity-score: uint,
    report-date: uint,
    status: (string-ascii 20),
    evidence-hash: (string-ascii 64)
  }
)

(define-map paper-integrity
  { paper-id: uint }
  {
    integrity-score: uint,
    plagiarism-flags: uint,
    data-quality-score: uint,
    reproducibility-verified: bool,
    last-audit-date: uint,
    misconduct-reports: uint
  }
)

(define-map audit-trail
  { paper-id: uint, action-id: uint }
  {
    action-type: (string-ascii 50),
    actor: principal,
    timestamp: uint,
    details: (string-ascii 200),
    hash-before: (optional (string-ascii 64)),
    hash-after: (optional (string-ascii 64))
  }
)

;; Public Functions

;; Upload research dataset
(define-public (upload-dataset
  (paper-id uint)
  (data-hash (string-ascii 64))
  (metadata-hash (string-ascii 64))
  (storage-location (string-ascii 200))
  (access-level (string-ascii 20)))
  (let
    ((dataset-id (var-get next-dataset-id)))
    (asserts! (> (len data-hash) u0) ERR-INVALID-HASH)
    (asserts! (> (len metadata-hash) u0) ERR-INVALID-HASH)

    ;; Store dataset information
    (map-set research-datasets
      { dataset-id: dataset-id }
      {
        paper-id: paper-id,
        data-hash: data-hash,
        metadata-hash: metadata-hash,
        storage-location: storage-location,
        access-level: access-level,
        upload-date: block-height,
        last-verified: u0,
        is-reproducible: false
      }
    )

    ;; Create audit trail entry
    (create-audit-entry paper-id "dataset-upload" tx-sender "Dataset uploaded" (some data-hash))

    ;; Update counter
    (var-set next-dataset-id (+ dataset-id u1))

    (ok dataset-id)
  )
)

;; Verify data reproducibility
(define-public (verify-reproducibility
  (dataset-id uint)
  (reproducibility-score uint)
  (verification-notes (string-ascii 500)))
  (let
    ((dataset (unwrap! (map-get? research-datasets { dataset-id: dataset-id }) ERR-DATA-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= reproducibility-score u0) (<= reproducibility-score u100)) ERR-INVALID-HASH)

    ;; Store verification results
    (map-set data-verification
      { dataset-id: dataset-id }
      {
        verifier: tx-sender,
        verification-date: block-height,
        verification-status: (if (>= reproducibility-score u70) "verified" "failed"),
        reproducibility-score: reproducibility-score,
        verification-notes: verification-notes
      }
    )

    ;; Update dataset status
    (map-set research-datasets
      { dataset-id: dataset-id }
      (merge dataset {
        last-verified: block-height,
        is-reproducible: (>= reproducibility-score u70)
      })
    )

    ;; Update paper integrity score
    (update-paper-integrity (get paper-id dataset) reproducibility-score)

    (ok true)
  )
)

;; Report plagiarism
(define-public (report-plagiarism
  (reported-paper uint)
  (source-paper uint)
  (similarity-score uint)
  (evidence-hash (string-ascii 64)))
  (let
    ((report-id (var-get next-report-id)))
    (asserts! (not (is-eq reported-paper source-paper)) ERR-INVALID-HASH)
    (asserts! (and (>= similarity-score u0) (<= similarity-score u100)) ERR-INVALID-HASH)
    (asserts! (>= similarity-score (var-get similarity-threshold)) ERR-PLAGIARISM-DETECTED)

    ;; Store plagiarism report
    (map-set plagiarism-reports
      { report-id: report-id }
      {
        reported-paper: reported-paper,
        source-paper: source-paper,
        reporter: tx-sender,
        similarity-score: similarity-score,
        report-date: block-height,
        status: "under-investigation",
        evidence-hash: evidence-hash
      }
    )

    ;; Update paper integrity flags
    (increment-plagiarism-flags reported-paper)

    ;; Create audit trail
    (create-audit-entry reported-paper "plagiarism-report" tx-sender "Plagiarism reported" (some evidence-hash))

    ;; Update counter
    (var-set next-report-id (+ report-id u1))

    (ok report-id)
  )
)

;; Resolve plagiarism report
(define-public (resolve-plagiarism-report (report-id uint) (resolution (string-ascii 20)))
  (let
    ((report (unwrap! (map-get? plagiarism-reports { report-id: report-id }) ERR-DATA-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Update report status
    (map-set plagiarism-reports
      { report-id: report-id }
      (merge report { status: resolution })
    )

    ;; Update paper integrity based on resolution
    (if (is-eq resolution "confirmed")
      (penalize-paper-integrity (get reported-paper report))
      (restore-paper-integrity (get reported-paper report))
    )

    (ok true)
  )
)

;; Conduct integrity audit
(define-public (conduct-integrity-audit (paper-id uint))
  (let
    ((current-integrity (default-to
      { integrity-score: u100, plagiarism-flags: u0, data-quality-score: u0,
        reproducibility-verified: false, last-audit-date: u0, misconduct-reports: u0 }
      (map-get? paper-integrity { paper-id: paper-id }))))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Update audit date and recalculate scores
    (let
      ((new-integrity-score (calculate-integrity-score paper-id)))
      (map-set paper-integrity
        { paper-id: paper-id }
        (merge current-integrity {
          integrity-score: new-integrity-score,
          last-audit-date: block-height
        })
      )
    )

    ;; Create audit trail
    (create-audit-entry paper-id "integrity-audit" tx-sender "Integrity audit conducted" none)

    (ok true)
  )
)

;; Read-only Functions

;; Get dataset information
(define-read-only (get-dataset (dataset-id uint))
  (map-get? research-datasets { dataset-id: dataset-id })
)

;; Get data verification
(define-read-only (get-data-verification (dataset-id uint))
  (map-get? data-verification { dataset-id: dataset-id })
)

;; Get plagiarism report
(define-read-only (get-plagiarism-report (report-id uint))
  (map-get? plagiarism-reports { report-id: report-id })
)

;; Get paper integrity score
(define-read-only (get-paper-integrity (paper-id uint))
  (map-get? paper-integrity { paper-id: paper-id })
)

;; Get audit trail
(define-read-only (get-audit-trail (paper-id uint) (action-id uint))
  (map-get? audit-trail { paper-id: paper-id, action-id: action-id })
)

;; Check if paper meets integrity standards
(define-read-only (meets-integrity-standards (paper-id uint))
  (match (map-get? paper-integrity { paper-id: paper-id })
    integrity (and (>= (get integrity-score integrity) u70)
                   (< (get plagiarism-flags integrity) u3)
                   (get reproducibility-verified integrity))
    false
  )
)

;; Private Functions

;; Create audit trail entry
(define-private (create-audit-entry
  (paper-id uint)
  (action-type (string-ascii 50))
  (actor principal)
  (details (string-ascii 200))
  (hash-after (optional (string-ascii 64))))
  (let
    ((action-id (get-next-action-id paper-id)))
    (map-set audit-trail
      { paper-id: paper-id, action-id: action-id }
      {
        action-type: action-type,
        actor: actor,
        timestamp: block-height,
        details: details,
        hash-before: none,
        hash-after: hash-after
      }
    )
  )
)

;; Get next action ID for paper
(define-private (get-next-action-id (paper-id uint))
  ;; Simplified - in practice would need proper counter management
  u1
)

;; Update paper integrity score
(define-private (update-paper-integrity (paper-id uint) (reproducibility-score uint))
  (let
    ((current-integrity (default-to
      { integrity-score: u100, plagiarism-flags: u0, data-quality-score: u0,
        reproducibility-verified: false, last-audit-date: u0, misconduct-reports: u0 }
      (map-get? paper-integrity { paper-id: paper-id }))))
    (map-set paper-integrity
      { paper-id: paper-id }
      (merge current-integrity {
        data-quality-score: reproducibility-score,
        reproducibility-verified: (>= reproducibility-score u70),
        integrity-score: (calculate-weighted-integrity-score
                          (get plagiarism-flags current-integrity)
                          reproducibility-score
                          (get misconduct-reports current-integrity))
      })
    )
  )
)

;; Increment plagiarism flags
(define-private (increment-plagiarism-flags (paper-id uint))
  (let
    ((current-integrity (default-to
      { integrity-score: u100, plagiarism-flags: u0, data-quality-score: u0,
        reproducibility-verified: false, last-audit-date: u0, misconduct-reports: u0 }
      (map-get? paper-integrity { paper-id: paper-id }))))
    (map-set paper-integrity
      { paper-id: paper-id }
      (merge current-integrity {
        plagiarism-flags: (+ (get plagiarism-flags current-integrity) u1),
        misconduct-reports: (+ (get misconduct-reports current-integrity) u1)
      })
    )
  )
)

;; Penalize paper integrity
(define-private (penalize-paper-integrity (paper-id uint))
  (let
    ((current-integrity (unwrap-panic (map-get? paper-integrity { paper-id: paper-id }))))
    (map-set paper-integrity
      { paper-id: paper-id }
      (merge current-integrity {
        integrity-score: (if (> (get integrity-score current-integrity) u30)
                           (- (get integrity-score current-integrity) u30)
                           u0)
      })
    )
  )
)

;; Restore paper integrity
(define-private (restore-paper-integrity (paper-id uint))
  (let
    ((current-integrity (unwrap-panic (map-get? paper-integrity { paper-id: paper-id }))))
    (map-set paper-integrity
      { paper-id: paper-id }
      (merge current-integrity {
        plagiarism-flags: (if (> (get plagiarism-flags current-integrity) u0)
                            (- (get plagiarism-flags current-integrity) u1)
                            u0)
      })
    )
  )
)

;; Calculate overall integrity score
(define-private (calculate-integrity-score (paper-id uint))
  (match (map-get? paper-integrity { paper-id: paper-id })
    integrity (calculate-weighted-integrity-score
                (get plagiarism-flags integrity)
                (get data-quality-score integrity)
                (get misconduct-reports integrity))
    u100
  )
)

;; Calculate weighted integrity score
(define-private (calculate-weighted-integrity-score (plagiarism-flags uint) (data-quality uint) (misconduct-reports uint))
  (let
    ((base-score u100)
     (plagiarism-penalty (* plagiarism-flags u20))
     (misconduct-penalty (* misconduct-reports u15))
     (data-quality-bonus (/ data-quality u2)))
    (if (> (+ plagiarism-penalty misconduct-penalty) base-score)
      u0
      (+ (- base-score plagiarism-penalty misconduct-penalty) data-quality-bonus)
    )
  )
)
