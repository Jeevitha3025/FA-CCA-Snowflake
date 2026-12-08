CREATE OR REPLACE VIEW fa_db.market.returns AS
SELECT ticker, trade_date, close,
  LN(close / LAG(close) OVER (PARTITION BY ticker ORDER BY trade_date)) AS log_ret
FROM fa_db.market.all_prices;

SELECT ticker,
  AVG(log_ret) AS mean_ret, MEDIAN(log_ret) AS median_ret,
  STDDEV(log_ret) AS volatility, SKEW(log_ret) AS skewness,
  KURTOSIS(log_ret) AS kurtosis
FROM fa_db.market.returns WHERE log_ret IS NOT NULL GROUP BY ticker;

-- 1-day VaR
SELECT ticker,
  -PERCENTILE_CONT(0.01) WITHIN GROUP (ORDER BY log_ret) AS var99_pct,
  -PERCENTILE_CONT(0.01) WITHIN GROUP (ORDER BY log_ret) * 1000000 AS var99_inr_1day,
  -PERCENTILE_CONT(0.01) WITHIN GROUP (ORDER BY log_ret) * 1000000 * SQRT(7) AS var99_inr_7day
FROM fa_db.market.returns WHERE log_ret IS NOT NULL
GROUP BY ticker;

SELECT s.ticker,
  REGR_SLOPE(s.log_ret, m.log_ret) AS beta
FROM fa_db.market.returns s
JOIN fa_db.market.returns m ON s.trade_date = m.trade_date
WHERE m.ticker = 'NSEI' AND s.ticker NOT IN ('NSEI','SOL_USD')
GROUP BY s.ticker;

SELECT trade_date,
  STDDEV(log_ret) OVER (ORDER BY trade_date
    ROWS BETWEEN 29 PRECEDING AND CURRENT ROW) AS roll_vol_30
FROM fa_db.market.returns WHERE ticker = 'AXISBANK';

WITH stats AS (
  SELECT ticker, AVG(log_ret) m, STDDEV(log_ret) s
  FROM fa_db.market.returns GROUP BY ticker
)
SELECT r.ticker, r.trade_date, ROUND(r.log_ret*100,3) AS return_pct
FROM fa_db.market.returns r
JOIN stats x ON r.ticker = x.ticker
WHERE ABS(r.log_ret - x.m) > 3 * x.s
ORDER BY r.ticker, r.trade_date;