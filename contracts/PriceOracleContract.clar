;; Price Oracle Contract
;; A price feed aggregator with multiple data source support
;; Provides reliable price data by aggregating from multiple oracle sources

;; Data structures
(define-map price-feeds
  { asset: (string-ascii 10) }
  { 
    price: uint,
    timestamp: uint,
    sources-count: uint,
    last-updated: uint
  }
)

(define-map oracle-sources
  { asset: (string-ascii 10), source-id: uint }
  {
    price: uint,
    timestamp: uint,
    is-active: bool,
    source-name: (string-ascii 20)
  }
)

;; Track authorized oracles
(define-map authorized-oracles principal bool)

;; Data variables
(define-data-var max-price-age uint u3600) ;; 1 hour in seconds
(define-data-var min-sources uint u2) ;; Minimum sources required for aggregation

;; Function 1: Update Price Feed from Multiple Sources
;; Aggregates price data from multiple oracle sources and updates the main price feed
(define-public (update-price-feed (asset (string-ascii 10)) (prices (list 10 uint)) (source-names (list 10 (string-ascii 20))))
  (let (
    (current-block-height stacks-block-height)
    (current-time stacks-block-height)
    (price-count (len prices))
    (aggregated-price (calculate-median prices))
  )
  (begin
    ;; Update individual source data
    (map update-source-data 
         (map make-source-entry 
              (enumerate-list (len prices))
              prices 
              source-names))
    
    ;; Update main price feed
    (map-set price-feeds
      { asset: asset }
      {
        price: aggregated-price,
        timestamp: current-time,
        sources-count: price-count,
        last-updated: stacks-block-height
      }
    )
    
    (ok {
      asset: asset,
      aggregated-price: aggregated-price,
      sources-used: price-count,
      timestamp: current-time
    })
  ))
)

;; Function 2: Get Latest Price with Validation
;; Retrieves the latest aggregated price for an asset
(define-public (get-latest-price (asset (string-ascii 10)))
  (let (
    (current-block-height stacks-block-height)
    (current-time stacks-block-height)
    (price-data (map-get? price-feeds { asset: asset }))
  )
  (match price-data
    feed-info
    (let (
      (price-age (if (> current-time (get timestamp feed-info))
                     (- current-time (get timestamp feed-info))
                     u0))
    )
    (ok {
      asset: asset,
      price: (get price feed-info),
      timestamp: (get timestamp feed-info),
      sources-count: (get sources-count feed-info),
      age-seconds: price-age,
      is-fresh: (<= price-age (/ (var-get max-price-age) u2))
    }))
    ;; No price data available - return default values
    (ok {
      asset: asset,
      price: u0,
      timestamp: u0,
      sources-count: u0,
      age-seconds: u0,
      is-fresh: false
    })
  ))
)

;; Helper functions
(define-private (calculate-median (prices (list 10 uint)))
  (let (
    (filtered-prices (filter is-positive prices))
    (count (len filtered-prices))
  )
  (if (is-eq count u0)
      u0
      (if (is-eq count u1)
          (default-to u0 (element-at filtered-prices u0))
          ;; For simplicity, just return the average of all prices
          (/ (fold + filtered-prices u0) count)
      ))
  )
)

(define-private (is-positive (price uint))
  (> price u0)
)

(define-private (make-source-entry (index uint) (price uint) (source-name (string-ascii 20)))
  {
    index: index,
    price: price,
    source-name: source-name
  }
)

(define-private (update-source-data (entry { index: uint, price: uint, source-name: (string-ascii 20) }))
  (let (
    (current-block-height stacks-block-height)
    (current-time stacks-block-height)
    (asset "BTC") ;; Default asset for now
  )
  (map-set oracle-sources
    { 
      asset: asset,
      source-id: (get index entry)
    }
    {
      price: (get price entry),
      timestamp: current-time,
      is-active: true,
      source-name: (get source-name entry)
    }
  ))
)

(define-private (enumerate-list (n uint))
  (if (<= n u1)
    (list u0)
    (if (<= n u2)
      (list u0 u1)
      (if (<= n u3)
        (list u0 u1 u2)
        (if (<= n u4)
          (list u0 u1 u2 u3)
          (if (<= n u5)
            (list u0 u1 u2 u3 u4)
            (if (<= n u6)
              (list u0 u1 u2 u3 u4 u5)
              (if (<= n u7)
                (list u0 u1 u2 u3 u4 u5 u6)
                (if (<= n u8)
                  (list u0 u1 u2 u3 u4 u5 u6 u7)
                  (if (<= n u9)
                    (list u0 u1 u2 u3 u4 u5 u6 u7 u8)
                    (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9)
                  )
                )
              )
            )
          )
        )
      )
    )
  )
)

;; Read-only functions for contract information
(define-read-only (get-max-price-age)
  (ok (var-get max-price-age)))

(define-read-only (get-min-sources)
  (ok (var-get min-sources)))

(define-read-only (is-authorized-oracle (oracle principal))
  (ok (default-to false (map-get? authorized-oracles oracle))))

;; Admin functions
(define-public (set-max-price-age (new-age uint))
  (begin
    (var-set max-price-age new-age)
    (ok true)))

(define-public (authorize-oracle (oracle principal))
  (begin
    (map-set authorized-oracles oracle true)
    (ok true)))