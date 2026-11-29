# Development checks.  `make check` runs everything CI runs.

EMACS ?= emacs
EL = dim-line-numbers.el
TESTS = dim-line-numbers-test.el
BATCH = $(EMACS) --batch -Q -L .

# Use an installed package-lint if there is one; otherwise install the latest
# into .elpa/ in this directory.
LOAD_PACKAGE_LINT = (progn \
  (require (quote package)) \
  (package-activate-all) \
  (unless (require (quote package-lint) nil t) \
    (setq package-user-dir (expand-file-name ".elpa")) \
    (add-to-list (quote package-archives) \
                 (quote ("melpa" . "https://melpa.org/packages/"))) \
    (package-initialize) \
    (unless (package-installed-p (quote package-lint)) \
      (package-refresh-contents) \
      (package-install (quote package-lint))) \
    (require (quote package-lint))))

.PHONY: check compile checkdoc lint test clean

check: compile checkdoc lint test

# Remove the .elc so the tests load the source.
compile:
	$(BATCH) --eval '(setq byte-compile-error-on-warn t)' \
	  -f batch-byte-compile $(EL); \
	status=$$?; rm -f $(EL:.el=.elc); exit $$status

# checkdoc-file reports problems as warnings but always exits 0.
checkdoc:
	@out=$$($(BATCH) --eval '(checkdoc-file "$(EL)")' 2>&1); \
	if [ -n "$$out" ]; then echo "$$out"; exit 1; fi; \
	echo "checkdoc: $(EL) clean"

lint:
	$(BATCH) --eval '$(LOAD_PACKAGE_LINT)' -f package-lint-batch-and-exit $(EL)

test:
	$(BATCH) -l $(TESTS) -f ert-run-tests-batch-and-exit

clean:
	rm -rf *.elc .elpa
