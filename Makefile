.PHONY: ci core-test purity gate

ci: purity core-test

gate:
	scripts/macbook-gate.sh $(SHA) $(if $(BASE),--base $(BASE),) $(if $(OUT),--out $(OUT),)

core-test:
	swift test --package-path Packages/DuoPlannerCore

purity:
	@if grep -R --include='*.swift' -nE '^[[:space:]]*(@[^[:space:]]+[[:space:]]+)*((public|package|internal|fileprivate|private)[[:space:]]+)?import[[:space:]]+(SwiftUI|SwiftData|CloudKit|UIKit|EventKit)\b' Packages/DuoPlannerCore; then \
		echo "DuoPlannerCore must not import SwiftUI, SwiftData, CloudKit, UIKit, or EventKit"; \
		exit 1; \
	fi
	@echo "DuoPlannerCore import check passed"
