# SPDX-FileCopyrightText: 2026 Slavi Pantaleev
#
# SPDX-License-Identifier: Apache-2.0

mise_data_dir := env("MISE_DATA_DIR", justfile_directory() / "var/mise")
mise_trusted_config_paths := justfile_directory() / "mise.toml"
# Environment for project tools and Git hooks: mise keeps its data under var/ instead of the global directory
mise_env := "env " + quote("MISE_DATA_DIR=" + mise_data_dir) + " " + quote("MISE_TRUSTED_CONFIG_PATHS=" + mise_trusted_config_paths)

# Show help by default
default:
	@just --list --justfile {{ justfile() }}

# Builds a development binary (target/debug/kukaroll)
build-dev *extra_args:
	RUST_BACKTRACE=1 cargo build --workspace {{ extra_args }}

# Builds an optimized release binary (target/release/kukaroll)
build-release *extra_args: (build-dev "--release")

# Runs the clippy linter
clippy *extra_args:
	cargo clippy --workspace --all-targets {{ extra_args }} -- -D warnings

# Checks formatting
fmt-check:
	cargo fmt --all -- --check

# Runs tests
test *extra_args:
	cargo test --workspace {{ extra_args }}

# Tests the release planning scripts
release-test:
	python3 -m unittest discover -s release -p 'test_*.py'

# Runs the REUSE compliance check
reuse-lint:
	reuse lint

# Checks dependencies for advisories, licenses and sources (needs cargo-deny and network access; CI runs it)
deny:
	cargo deny --locked check

# Builds the container image
image tag="kukaroll:dev":
	docker build --tag {{ tag }} .

# Runs everything CI would run (except the image build)
check: fmt-check clippy test release-test reuse-lint

# End-to-end test of the image (runs a privileged container that acts on this host; see the script)
e2e tag="kukaroll:dev": (image tag)
	bin/e2e.sh {{ tag }}

# Invokes mise with the project-local data directory
mise *args: _ensure_mise_data_directory
	@{{ mise_env }} mise {{ args }}

# Runs prek (pre-commit hooks manager) with the given arguments
prek *args: _ensure_mise_tools_installed
	@{{ mise_env }} mise exec -- prek {{ args }}

# Runs pre-commit hooks on staged files
prek-run-on-staged *args: _ensure_mise_tools_installed
	@{{ mise_env }} mise exec -- prek run {{ args }}

# Runs pre-commit hooks on all files
prek-run-on-all *args: _ensure_mise_tools_installed
	@{{ mise_env }} mise exec -- prek run --all-files {{ args }}

# Installs the git hooks for all worktrees. They use the mise shim, so they follow the prek version in mise.toml.
prek-install-git-pre-commit-hook: _ensure_mise_tools_installed
	@{{ mise_env }} mise exec -- prek install --scope repo --hook-command {{ quote(mise_env + " " + quote(mise_data_dir / "shims/prek")) }}

# Internal - ensures var/mise directory exists
_ensure_mise_data_directory:
	@mkdir -p {{ quote(mise_data_dir) }}

# Internal - ensures mise tools are installed
_ensure_mise_tools_installed: _ensure_mise_data_directory
	@{{ mise_env }} mise install --quiet
