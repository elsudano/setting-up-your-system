SHELL = /bin/bash
INVENTORY = inventory.yml
PYTHON_VERSION = 3
VIRTUALENV = venv
VAULT_ANSIBLE = vault
NUM = $(shell ls -A roles/ | wc -l)
ANSIBLE_VAULT_FILES =: find . -type f -name vault.yml -not -path '*/*.template/*'

.PHONY: help
help:
	@echo -e "\n\e[36mIf you want run the role in Debug Mode, you just use the command: \e[97mmake ansible-run EXTRA=\"-l local --skip-tags remote_manager -vvv\"\e[0m\n"
	@grep -oE '^[a-zA-Z0-9_-]+:.*?## .*$$|\*\+[%0-9a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
	| awk 'BEGIN {FS = ":.*?## "}{printf "\033[36m%-30s\033[39m %s\n", $$1, $$2}' \
	| sort -u

$(VIRTUALENV): .virtualenv_packages
	@if [ ! -d "$(VIRTUALENV)" ]; then \
		python$(PYTHON_VERSION) -m venv $(VIRTUALENV); \
		$(call virtualenv, $(VIRTUALENV), pip install --no-cache-dir --upgrade 'ansible' 'pip' 'passlib'); \
	fi

ansible-check: .requirements ## Perform an Ansible check
	$(call virtualenv, $(VIRTUALENV), ansible-playbook -i $(INVENTORY) site.yml --diff --check $(EXTRA))

ansible-run: .requirements ## Perform an Ansible execution
	$(call virtualenv, $(VIRTUALENV), ansible-playbook -i $(INVENTORY) site.yml --diff $(EXTRA))

ansible-inventory: .requirements ## You can see all the hosts that you have in your inventory or just one using HOST=server
ifeq ($(HOST),)	
	$(call virtualenv, $(VIRTUALENV), ansible-inventory --inventory $(INVENTORY) --list $(EXTRA))
else
	$(call virtualenv, $(VIRTUALENV), ansible-inventory --inventory $(INVENTORY) --host $(HOST) $(EXTRA))
endif

molecule-check: $(VIRTUALENV) ## You can check if the role is ok
	$(call virtualenv, $(VIRTUALENV), molecule check)

encrypt: ## Encrypt files for uploading to repository
	$(call virtualenv, $(VIRTUALENV), ansible-vault encrypt vault/*.yml > /dev/null)
	$(call virtualenv, $(VIRTUALENV), ansible-vault encrypt $(ANSIBLE_VAULT_FILES) > /dev/null)

decrypt: ## Decrypt files for working with them
	$(call virtualenv, $(VIRTUALENV), ansible-vault decrypt vault/*.yml > /dev/null)
	$(call virtualenv, $(VIRTUALENV), ansible-vault decrypt $(ANSIBLE_VAULT_FILES) > /dev/null)

.PHONY: upload
upload: encrypt .upload decrypt ## Encrypt vault files and add, commit the files with message, for e.g. upload MESSAGE="Add files"

.PHONY: download
download: .download decrypt ## Downloading the files and decrypt vault files for editing ¡¡WARNING!! this operation push in stash your changes

.ONESHELL:
documentation: $(VIRTUALENV) ## Make the documentation of the role, you can change the role and run this target to create a new README.md
	@cd $(VIRTUALENV)

clean: ## Clean the environment
	@rm -Rf $(VIRTUALENV)/ *.retry
	@rm -Rf roles/*.*

#------------------------------------------------
#|               Private targets                |
#------------------------------------------------
define virtualenv
	(source $1/bin/activate && $2;)
endef

.check_vault_file: $(VAULT_ANSIBLE)/credentials.txt
	@bash -c 'if [ ! -s $(VAULT_ANSIBLE)/credentials.txt ]; then echo "Please create the $(VAULT_ANSIBLE)/credentials.txt file with the password inside"; fi;'

.virtualenv_packages:
	@if ! apt list --installed python$(PYTHON_VERSION)-virtualenv >/dev/null 2>&1; then \
		echo "Instalando dependencias de python-virtualenv..."; \
		sudo apt-get update; sudo apt-get -y install python$(PYTHON_VERSION)-virtualenv python$(PYTHON_VERSION)-venv; \
	fi

.upload:
ifeq ($(MESSAGE),)
	@echo "Error: MESSAGE is not set, please use the variable MESSAGE before to upload the code, like that: make 06_upload MESSAGE=Add new files"
else
	@git add .
	@git commit -m "$(MESSAGE)"
	@git push
endif

.download:
	@git stash push -a
	@git pull --rebase
	@git stash pop

.requirements: $(VIRTUALENV) requirements.yml
ifeq ($(NUM),0)
	$(call virtualenv, $(VIRTUALENV), ansible-galaxy install -r requirements.yml -p roles/)
endif

.PHONY: $(PHONY)
.DEFAULT_GOAL: help
