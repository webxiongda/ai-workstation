#!/usr/bin/env bash
# Engineering enhancements: curated ECC + Ponytail.
# Expects bootstrap.sh to have defined: ROOT, TARGET_HOME, BACKUP_DIR, DRY_RUN,
# WITH_ECC, WITH_PONYTAIL, step/ok/warn/dim/die/have.

install_integrations() {
  case "${MODE:-all}" in
    all|stack|integrations) ;;
    *) dim "当前模式不安装工程增强"; return 0 ;;
  esac

  if [ "${WITH_ECC:-1}" != "1" ] && [ "${WITH_PONYTAIL:-1}" != "1" ]; then
    dim "ECC / Ponytail 均已关闭"
    return 0
  fi

  step "工程增强：ECC 精选 + Ponytail"
  have python3 || die "缺少 python3，无法安装 ECC / Ponytail 集成"

  local args=(--root "$ROOT"
    --target-home "$TARGET_HOME"
    --backup-dir "$BACKUP_DIR"
    --ecc-dir "$ROOT/modules/ECC"
    --ponytail-dir "$ROOT/modules/ponytail"
    --selection "$ROOT/payload/integrations/ecc/selection.json")

  [ "${WITH_ECC:-1}" = "1" ] || args+=(--no-ecc)
  [ "${WITH_PONYTAIL:-1}" = "1" ] || args+=(--no-ponytail)
  [ "$DRY_RUN" = "1" ] && args+=(--dry-run)

  if python3 "$ROOT/scripts/install-integrations.py" "${args[@]}"; then
    ok "工程增强完成"
    dim "ECC: 12 Skills / 10 Agents / 10 Commands；Ponytail: 常驻插件"
    dim "重开 OpenCode 会话，或执行 /reload"
  else
    warn "工程增强未完全成功；OpenCode 主配置不受影响"
  fi
}
