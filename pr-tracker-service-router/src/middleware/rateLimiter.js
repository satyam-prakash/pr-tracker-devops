/**
 * rateLimiter.js — Express rate-limiting middleware for the API Gateway.
 *
 * Strategy:
 *   - General API calls:  100 req / 15 min per IP
 *   - Auth endpoints:      10 req / 15 min per IP (brute-force protection)
 *   - AI endpoints:         5 req / 1  min per IP (expensive LLM calls)
 *
 * Uses RedisStore (via REDIS_URL) when deployed in High-Availability multi-EC2 mode,
 * falling back to in-memory storage for local single-node development.
 */

const rateLimit = require("express-rate-limit");
const { RedisStore } = require("rate-limit-redis");
const { createClient } = require("redis");

let redisClient = null;

if (process.env.REDIS_URL) {
    redisClient = createClient({ url: process.env.REDIS_URL });
    redisClient.on("error", (err) => {
        console.error("[rateLimiter] Redis client error:", err.message);
    });
    redisClient.connect().catch((err) => {
        console.error("[rateLimiter] Failed to connect to Redis:", err.message);
    });
}

// ── Shared window helper ───────────────────────────────────────────────────
const makeHandler = (max, windowMs, message, prefix) =>
    rateLimit({
        windowMs,
        max,
        standardHeaders: true,   // Return rate limit info in the `RateLimit-*` headers
        legacyHeaders: false,    // Disable the `X-RateLimit-*` headers
        message: { error: message },
        skipSuccessfulRequests: false,
        passOnStoreError: true,  // Fail open if Redis is temporarily unreachable
        ...(redisClient
            ? {
                  store: new RedisStore({
                      prefix,
                      sendCommand: (...args) => redisClient.sendCommand(args),
                  }),
              }
            : {}),
    });

// ── Rate limiters ──────────────────────────────────────────────────────────

/** General API limiter — applied to all routes */
const generalLimiter = makeHandler(
    100,
    15 * 60 * 1000,
    "Too many requests — please try again in 15 minutes",
    "rl:general:"
);

/** Auth endpoints (login, callback) — tighter window */
const authLimiter = makeHandler(
    10,
    15 * 60 * 1000,
    "Too many authentication attempts — please try again in 15 minutes",
    "rl:auth:"
);

/** AI analysis endpoints — expensive, slow window */
const aiLimiter = makeHandler(
    5,
    60 * 1000,
    "AI analysis rate limit reached — please wait a minute before retrying",
    "rl:ai:"
);

module.exports = { generalLimiter, authLimiter, aiLimiter };
