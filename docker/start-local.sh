#!/usr/bin/env bash
set -euo pipefail

cd /home/frappe
sudo chown frappe:frappe frappe-bench

if [ ! -d frappe-bench/apps/frappe ]; then
    bench init --ignore-exist --frappe-branch "$FRAPPE_BRANCH" \
        --skip-assets --skip-redis-config-generation frappe-bench
    yarn cache clean
fi

cd frappe-bench
yarn cache clean
bench set-config -g db_host mariadb
bench set-config -g redis_cache redis://redis:6379
bench set-config -g redis_queue redis://redis:6379
bench set-config -g redis_socketio redis://redis:6379
bench set-config -g serve_default_site true
sed -i '/^redis_/d; /^watch:/d' Procfile
sed -i 's/^web:.*/web: bench serve --host 0.0.0.0 --port 8000/' Procfile

finish_app_install() {
    python3 - "$1" <<'PY'
import sys
from bench.app import install_app
from bench.utils import setup_logging

setup_logging(".")
install_app(sys.argv[1], bench_path=".", skip_assets=True, restart_bench=False)
PY
}

if [ ! -d apps/erpnext ]; then
    bench get-app --branch "$ERPNEXT_BRANCH" --skip-assets https://github.com/frappe/erpnext \
        || yarn cache clean
fi
if ! grep -Fxq erpnext sites/apps.txt; then
    yarn cache clean
    finish_app_install erpnext
fi
yarn cache clean

if [ ! -e apps/hrms ]; then
    bench get-app --soft-link --skip-assets /workspace/hrms || yarn cache clean
fi
if ! grep -Fxq hrms sites/apps.txt; then
    yarn cache clean
    finish_app_install hrms
fi
yarn cache clean

if [ ! -f "sites/$SITE_NAME/site_config.json" ]; then
    bench new-site "$SITE_NAME" \
        --mariadb-root-password "$DB_ROOT_PASSWORD" \
        --admin-password "$ADMIN_PASSWORD" --no-mariadb-socket
fi

if [ ! -f sites/.hrms-local-ready ]; then
    bench --site "$SITE_NAME" install-app hrms
    bench --site "$SITE_NAME" set-config developer_mode 1
    bench --site "$SITE_NAME" enable-scheduler
    if [ ! -f sites/.hrms-local-app-assets-ready ]; then
        bench build --apps erpnext,hrms
        touch sites/.hrms-local-app-assets-ready
    fi
    # Page builds resolve imports relative to the mounted checkout.
    mkdir -p apps/hrms/node_modules/@framework apps/hrms/node_modules/@vueuse
    ln -sfn /home/frappe/frappe-bench/apps/frappe/ui apps/hrms/node_modules/@framework/ui
    for package in vue frappe-ui; do
        ln -sfn "/home/frappe/frappe-bench/apps/frappe/island-toolchain/node_modules/$package" \
            "apps/hrms/node_modules/$package"
    done
    ln -sfn /home/frappe/frappe-bench/apps/frappe/island-toolchain/node_modules/@vueuse/core \
        apps/hrms/node_modules/@vueuse/core
    bench build --app frappe
    # The upstream build reports page failures without a nonzero exit status.
    node apps/frappe/ui/vite/island/build-pages.js --production
    yarn cache clean
    bench --site "$SITE_NAME" clear-cache
    touch sites/.hrms-local-ready
fi

bench use "$SITE_NAME"
exec bench start
