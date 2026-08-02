# Examples

## Single repo query

```bash
# Build a graph for your project
graphify-build.sh /path/to/my-project

# Ask questions
graphify-query-all.sh "How does authentication work?"

# Check impact before committing
graphify-impact.sh src/auth/login.ts
```

## Multi-repo setup

```bash
# Set your repos
export GRAPHIFY_REPOS="/path/to/api:/path/to/frontend:/path/to/shared-lib"

# Build all graphs + merge into system graph
graphify-build.sh

# Query across all repos
graphify-query-all.sh "Which services call the payment API?"

# Impact analysis with depth control
graphify-impact.sh src/payments/stripe.ts --depth 3
```

## CI/CD integration

```bash
# In your CI pipeline — rebuild on push
graphify-auto-rebuild.sh /path/to/repo

# Or rebuild all repos nightly
graphify-auto-rebuild.sh --all
```

## Cron setup

```cron
# Rebuild all graphs daily at 4am
0 4 * * * GRAPHIFY_REPOS=/path/repo1:/path/repo2 /usr/local/bin/graphify-build.sh >> /var/log/graphify.log 2>&1
```

## Example output

After running `graphify-impact.sh src/auth/middleware.ts`:

```
Impact analysis: src/auth/middleware.ts
  File: src/auth/middleware.ts
  Direct nodes: 3
  Affected nodes (depth 2): 47
    [function] validateToken, refreshSession, checkPermissions
    [api-route] /api/users, /api/admin, /api/bookings
      ... and 12 more
    [component] LoginForm, ProtectedRoute, AdminPanel
      ... and 8 more
  WARNING: HIGH IMPACT — 47 affected nodes!
```
