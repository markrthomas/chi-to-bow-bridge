.PHONY: all help test sim cocotb integration-test docs uvm-pdf clean doctor waves gtkwave wave oss-regress oss-regress-coverage \
        lint check regress coverage formal ci

.DEFAULT_GOAL := help

all: test integration-test docs

# help: grouped target list (does not run any gate). `all` remains this
# repo's no-arg default; run `make help` explicitly for the summary.
help:
	@echo "chi-to-bow-bridge -- make targets (see DV_STANDARDS.md)"
	@echo ""
	@echo "Tests:"
	@echo "  test, sim          Cocotb functional testbench (test/)"
	@echo "  cocotb             Alias for test"
	@echo "  integration-test   Closed-loop integration sim (integration/)"
	@echo ""
	@echo "Gates:"
	@echo "  check              Light local gate: lint + test"
	@echo "  lint               Verilator RTL lint (vlate_bench)"
	@echo "  regress            lint + test + integration-test + vlate_bench run"
	@echo "  coverage           Verilator structural coverage (OSS regression)"
	@echo "  stress             stress / randomized simulation (n/a stub if none)"
	@echo "  formal             SymbiYosys BMC/cover proofs (skips if sby absent)"
	@echo "  ci                 regress + coverage (comprehensive local run)"
	@echo ""
	@echo "Other:"
	@echo "  docs               Build spec/plan/UVM/Verilator PDFs"
	@echo "  uvm-pdf            Build only the UVM bench PDFs"
	@echo "  waves              Dump waves of the random test (fresh seed; SEED=<n> to replay)"
	@echo "  wave, gtkwave      waves, then open in GTKWave with the curated layout"
	@echo "  oss-regress        Full OSS regression (Icarus + docs + Verilator)"
	@echo "  oss-regress-coverage  oss-regress plus structural coverage"
	@echo "  doctor             Check local toolchain/setup"
	@echo "  clean              Remove build/sim/coverage artifacts"
	@echo "  swarm      Swarm A (verification) via Claude Code; swarm-rr = Swarm B (random regression); swarm-dry = show the command"
	@echo "  batch      the Railway batch (docker/entrypoint.sh ci); board = swarm status; heavy T=<t> = one heavy target at a time"
	@echo "  swarm-profile / swarm-kit-check   print .claude/swarm.env / check kit drift (shared kit: markrthomas/dv-swarm-kit)"

test sim:
	$(MAKE) -C test clean
	$(MAKE) -C test

# cocotb: cross-repo alias for the cocotb functional tier (this repo calls it `test`/`sim`).
cocotb: test

integration-test:
	$(MAKE) -C integration clean
	$(MAKE) -C integration

docs:
	$(MAKE) -C docs
	$(MAKE) -C uvm_bench pdf
	$(MAKE) -C vlate_bench pdf

# UVM bench Markdown → PDF only (README + QUICKREF + ONBOARDING). Requires pandoc (+ PDF backend).
uvm-pdf:
	$(MAKE) -C uvm_bench pdf

waves:
	$(MAKE) -C test waves

gtkwave wave:
	$(MAKE) -C test gtkwave

clean:
	$(MAKE) -C test clean
	$(MAKE) -C integration clean
	$(MAKE) -C docs clean
	$(MAKE) -C uvm_bench clean-pdf
	$(MAKE) -C vlate_bench clean-pdf
	rm -f results.xml

# Full OSS regression (Icarus cocotb + docs + Verilator lint + vlate_bench run). Needs `verilator` on PATH.
oss-regress:
	./scripts/oss-regress.sh

# Same as oss-regress, plus structural coverage: builds `obj_dir_cov/`, emits `vlate_bench/vlate_coverage.info`.
oss-regress-coverage:
	OSS_COVERAGE=1 ./scripts/oss-regress.sh

# Standard DV gate targets (consistent with other RTL repos).
# lint: Verilator RTL lint via vlate_bench.
lint:
	$(MAKE) -C vlate_bench lint

# check: light local gate — lint + the cocotb functional tier. Fast enough to run on every save.
check: lint test
	@echo "[CHECK] lint + cocotb PASSED"

# regress: fast CI gate — lint + Cocotb directed + integration + Verilator C++ TB.
regress: lint test integration-test
	$(MAKE) -C vlate_bench run
	@echo "[REGRESS] lint + cocotb + integration + vlate_bench PASSED"

# coverage: Verilator structural coverage via vlate_bench (OSS).
coverage: oss-regress-coverage

# formal: SymbiYosys BMC + cover proofs in verification/formal/.
#         Checks no-double-alloc on pending txn table, FIFO count bounds,
#         BoW flit ordering (no REQ_HDR during write-data burst), and
#         cover goals for end-to-end WRITE_ACK and READ_RESP transactions.
formal:
	@if command -v sby >/dev/null 2>&1; then \
		$(MAKE) -C $(CURDIR)/verification/formal; \
	else \
		echo "[FORMAL] sby not found; install SymbiYosys (OSS CAD Suite) to run formal"; \
		echo "         Properties are in verification/formal/chi_bow_props.sv"; \
		exit 0; \
	fi

# ci: comprehensive local run — regress + coverage.
ci: regress coverage
	@echo "[CI] All gates passed."

doctor:
	@echo "== Tool checks =="
	@command -v make >/dev/null 2>&1 || (echo "ERROR: make not found"; exit 1)
	@command -v python3 >/dev/null 2>&1 || (echo "ERROR: python3 not found"; exit 1)
	@command -v iverilog >/dev/null 2>&1 || (echo "ERROR: iverilog not found"; exit 1)
	@command -v vvp >/dev/null 2>&1 || (echo "ERROR: vvp not found"; exit 1)
	@command -v pandoc >/dev/null 2>&1 || (echo "ERROR: pandoc not found"; exit 1)
	@command -v cocotb-config >/dev/null 2>&1 || (echo "ERROR: cocotb-config not found (install cocotb or add ~/.local/bin to PATH)"; exit 1)
	@echo "make:        $$(command -v make)"
	@echo "python3:     $$(command -v python3)"
	@echo "iverilog:    $$(command -v iverilog)"
	@echo "vvp:         $$(command -v vvp)"
	@echo "pandoc:      $$(command -v pandoc)"
	@echo "cocotb-config:$$(command -v cocotb-config)"
	@echo "== Python/cocotb checks =="
	@python3 -c "import cocotb; print('cocotb import: OK (' + cocotb.__version__ + ')')" || (echo "ERROR: python3 cannot import cocotb"; exit 1)
	@python3 -c "import pytest; print('pytest import: OK (' + pytest.__version__ + ')')" 2>/dev/null || echo "pytest not installed (optional; improves cocotb assertion messages)"
	@echo "== Environment hints =="
	@echo "VIRTUAL_ENV=$${VIRTUAL_ENV:-<unset>}"
	@echo "PYTHONHOME=$${PYTHONHOME:-<unset>}"
	@echo "Doctor check passed."

# Standard DV target (DV_STANDARDS.md)
.PHONY: stress
stress:
	@echo "[STRESS] n/a: no stress/randomized tier in this repo yet (see DV_STANDARDS.md)"

# shared swarm/infra targets (markrthomas/dv-swarm-kit)
include swarm.mk

# shared DV metrics targets: metrics dashboard rr-metrics railway-import (markrthomas/dv-swarm-kit)
include metrics/metrics.mk
