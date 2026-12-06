.PHONY: install build tf-init tf-plan tf-apply tf-destroy bootstrap-monitor deploy status health logs poller-run

NODE_SERVICES := pr-tracker-service-router pr-tracker-backend pr-tracker-main-backend pr-tracker-ai-agent pr-tracker-mongodb pr-tracker-poller

# ── Local / Host Setup & Build ────────────────────────────────────
install:
	@for dir in $(NODE_SERVICES) pr-tracker-client; do \
		echo "Installing $$dir..." && (cd $$dir && npm ci); \
	done

build:
	cd pr-tracker-client && npm run build

# ── Cloud Infrastructure (Multi-AZ HA Terraform) ──────────────────
tf-init:
	cd terraform && terraform init

tf-plan:
	cd terraform && terraform plan

tf-apply:
	cd terraform && terraform apply

tf-destroy:
	cd terraform && terraform destroy

# ── Configuration & Zero-Downtime Rolling Deployment (Ansible) ────
bootstrap-monitor:
	ansible-playbook -i ansible/aws_ec2.yml ansible/playbooks/bootstrap_monitor.yml

deploy:
	ansible-playbook -i ansible/aws_ec2.yml ansible/playbooks/deploy.yml

# ── Service Management & Observability (systemd + Nagios) ─────────
status:
	sudo systemctl status nginx pr-tracker-gateway pr-tracker-auth pr-tracker-main pr-tracker-ai pr-tracker-mongodb --no-pager

health:
	@echo "--- nginx ---"        && curl -sf -o /dev/null http://127.0.0.1/ && echo "ok" || echo "down"
	@echo "--- gateway ---"      && curl -sf http://127.0.0.1:5003/api/health || echo "down"
	@echo "--- auth ---"         && curl -sf http://127.0.0.1:5005/health || echo "down"
	@echo "--- main ---"         && curl -sf http://127.0.0.1:5002/api/health || echo "down"
	@echo "--- ai-agent ---"     && curl -sf http://127.0.0.1:5001/health || echo "down"
	@echo "--- mongodb-svc ---"  && curl -sf http://127.0.0.1:5004/health || echo "down"

logs:
	sudo journalctl -u 'pr-tracker-*' -u nginx -f -n 100

poller-run:
	POLL_INTERVAL_MS=0 node pr-tracker-poller/src/index.js
