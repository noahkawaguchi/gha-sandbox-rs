####################################################################################################
# Config
####################################################################################################

set dotenv-load

pg-tag := '18.6-alpine3.24' # Should match the tag in `ci-cd.yml`

everything-flags := '--workspace --all-targets'

####################################################################################################
# All checks to match CI
####################################################################################################

# Run tests, lints, format checking, and spell checking to match CI (default recipe)
all-checks: (test '--quiet') lint fmt-check spell-check

####################################################################################################
# Testing
####################################################################################################

test-db-name := 'sandbox_test_db'
test-db-port := '2345'
test-db-url := 'postgres://$POSTGRES_USER:$POSTGRES_PASSWORD@localhost:' \
               + test-db-port + '/$POSTGRES_DB'

# Run tests using an ephemeral Postgres container (default recipe)
test *ARGS:
    #!/usr/bin/env bash
    trap 'just test-clean' EXIT

    if docker inspect {{ test-db-name }} >/dev/null 2>&1; then \
        docker rm -f {{ test-db-name }}; sleep 3; \
    fi
    docker run --rm --name {{ test-db-name }} --env-file .env -p {{ test-db-port }}:5432 -d \
        postgres:{{ pg-tag }}
    until docker exec {{ test-db-name }} pg_isready > /dev/null 2>&1; do sleep 1; done
    DATABASE_URL={{test-db-url}} just test-only {{ ARGS }}

# Inner test helper with no setup/teardown (factored out for CI)
[private]
test-only *ARGS:
    cargo test {{ everything-flags }} {{ ARGS }}

# Stop the test database container
[private]
test-clean:
    docker stop {{ test-db-name }}

####################################################################################################
# Other checks
####################################################################################################

# Lint with Clippy (denying warnings) and ast-grep (all rules set to error severity)
lint *ARGS:
    CARGO_BUILD_WARNINGS=deny cargo clippy {{ everything-flags }} {{ ARGS }}
    ast-grep test && ast-grep scan --error

# Lint for aarch64-unknown-linux-gnu, x86_64-unknown-linux-gnu, and aarch64-apple-darwin
lint-targets: (lint '--target' 'aarch64-unknown-linux-gnu') \
              (lint '--target' 'x86_64-unknown-linux-gnu') \
              (lint '--target' 'aarch64-apple-darwin')

# Check formatting
fmt-check:
    RUSTUP_TOOLCHAIN=nightly cargo fmt --all --check && echo 'Formatting check passed'

# Apply formatting changes
fmt:
    RUSTUP_TOOLCHAIN=nightly cargo fmt --all

# Check spelling with Codebook
spell-check:
    git ls-files -z | xargs -0 codebook-lsp lint
