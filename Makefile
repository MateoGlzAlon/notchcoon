NAME := Notchcoon

.DEFAULT_GOAL := help
.PHONY: help build run renew update certificate stop test clean

help: ## Show this list
	@awk -F ':.*## ' '/^[a-z]+:.*## / { printf "  make %-11s %s\n", $$1, $$2 }' $(MAKEFILE_LIST)

build: ## Build and sign Notchcoon.app
	./build.sh

run: build stop ## Build it and open the new version, closing the old one
	open $(NAME).app

renew: build stop ## Build it, copy it to Applications and open it
	ditto $(NAME).app /Applications/$(NAME).app
	open /Applications/$(NAME).app

update: ## Download the latest version and install it
	git pull --ff-only
	$(MAKE) renew

certificate: ## Sign with your own certificate, so no other program can use the permissions of Notchcoon
	./certificate.sh
	$(MAKE) renew
	$(MAKE) stop
	tccutil reset All dev.notchcoon.app
	open /Applications/$(NAME).app

stop: ## Quit Notchcoon (its clipboard history is lost)
	@pkill -U $$(id -u) -x $(NAME) || true
	@while pgrep -U $$(id -u) -x $(NAME) > /dev/null; do sleep 0.1; done

test: ## Run the tests
	swift test

clean: ## Delete everything that was built
	rm -rf .build $(NAME).app
