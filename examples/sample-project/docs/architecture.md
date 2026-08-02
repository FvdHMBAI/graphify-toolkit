# Architecture

## Overview

The sample project demonstrates a typical API structure with:

- **Auth layer** — JWT-based authentication via [middleware](../src/auth/middleware.ts)
- **API routes** — User management and health checks
- **Utils** — Shared helpers like [JWT utilities](../src/utils/jwt.ts)

## Data flow

1. Request arrives at API endpoint
2. Auth middleware extracts and verifies JWT
3. Route handler processes the request
4. Response returned

## Security

All protected endpoints require a valid JWT token.
Admin-only endpoints check the `role` claim.
