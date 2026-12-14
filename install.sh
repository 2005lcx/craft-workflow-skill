#!/usr/bin/env bash
# 跨平台无损部署脚本（macOS / Linux / WSL）
# 支持平台：OpenAI Codex, Google Antigravity, DeepSeek Harness (dsh), Claude Code, OpenCode

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_SRC="${SCRIPT_DIR}/skills/craft-workflow"
SNIPPET_FILE="${SCRIPT_DIR}/rules/AGENTS.snippet.md"
AGY_RULE_SRC="${SCRIPT_DIR}/rules/antigravity-craft-workflow-guard.md"

TARGET_HOME="${HOME}"
PROJECT_PATH=""
UNINSTALL=0
PLATFORMS="all"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --platforms) PLATFORMS="$2"; shift 2 ;;
    --project) PROJECT_PATH="$2"; shift 2 ;;
    --home) TARGET_HOME="$2"; shift 2 ;;
    --uninstall) UNINSTALL=1; shift ;;
    *) echo "未知参数: $1" >&2; exit 1 ;;
  esac
done

MARKER_BEGIN="<!-- BEGIN CRAFT-WORKFLOW-GUARD -->"
MARKER_END="<!-- END CRAFT-WORKFLOW-GUARD -->"

# 同步或移除技能目录
sync_skill() {
  local dest="$1"
  local label="$2"
  if [[ "${UNINSTALL}" -eq 1 ]]; then
    if [[ -d "${dest}" ]]; then
      rm -rf "${dest}"
      echo "[${label}] 已移除技能目录: ${dest}"
    fi
    return
  fi
  rm -rf "${dest}"
  mkdir -p "$(dirname "${dest}")"
  cp -R "${SKILL_SRC}" "${dest}"
  echo "[${label}] 已安装技能: ${dest}"
}

# 无损注入或剥离规则标记块
update_rule_block() {
  local rule_file="$1"
  local label="$2"
  python3 - "$rule_file" "$SNIPPET_FILE" "$UNINSTALL" "$MARKER_BEGIN" "$MARKER_END" "$label" <<'PY'
import os, re, sys

rule_file, snippet_file, uninstall, begin, end, label = sys.argv[1:]
uninstall = (uninstall == "1")
snippet = open(snippet_file, "r", encoding="utf-8").read().strip()
existing = open(rule_file, "r", encoding="utf-8").read() if os.path.exists(rule_file) else ""
pattern = re.compile(r"\r?\n?" + re.escape(begin) + r".*?" + re.escape(end) + r"\r?\n?", re.S)

if uninstall:
    if not os.path.exists(rule_file):
        sys.exit(0)
    if pattern.search(existing):
        cleaned = pattern.sub("\n", existing).strip()
        if not cleaned:
            os.remove(rule_file)
            print(f"[{label}] 已移除空规则文件: {rule_file}")
        else:
            with open(rule_file, "w", encoding="utf-8") as f:
                f.write(cleaned + "\n")
            print(f"[{label}] 已无损剥离规则块（保留原有内容）: {rule_file}")
    sys.exit(0)

os.makedirs(os.path.dirname(rule_file), exist_ok=True)
if not existing.strip():
    new_content = snippet + "\n"
elif pattern.search(existing):
    new_content = pattern.sub("\n\n" + snippet + "\n", existing).strip() + "\n"
else:
    new_content = existing.rstrip() + "\n\n" + snippet + "\n"

with open(rule_file, "w", encoding="utf-8") as f:
    f.write(new_content)
print(f"[{label}] 已更新工作前必读规则: {rule_file}")
PY
}

if [[ -n "${PROJECT_PATH}" ]]; then
  mkdir -p "${PROJECT_PATH}"
  RESOLVED_PROJ="$(cd "${PROJECT_PATH}" && pwd)"
  echo "=== 项目级部署模式: ${RESOLVED_PROJ} ==="
  sync_skill "${RESOLVED_PROJ}/.agents/skills/craft-workflow" "Project (.agents)"
  sync_skill "${RESOLVED_PROJ}/.claude/skills/craft-workflow" "Project (.claude)"
  update_rule_block "${RESOLVED_PROJ}/AGENTS.md" "Project AGENTS.md"
  update_rule_block "${RESOLVED_PROJ}/CLAUDE.md" "Project CLAUDE.md"
  exit 0
fi

has_platform() {
  [[ "${PLATFORMS}" == "all" ]] || [[ ",${PLATFORMS}," == *",$1,"* ]]
}

echo "=== 全局部署模式 (Home: ${TARGET_HOME}) ==="

if has_platform "shared" || has_platform "deepseek" || has_platform "codex" || has_platform "opencode"; then
  sync_skill "${TARGET_HOME}/.agents/skills/craft-workflow" "Shared (~/.agents)"
fi

if has_platform "antigravity"; then
  sync_skill "${TARGET_HOME}/.gemini/config/skills/craft-workflow" "Google Antigravity"
  AGY_DEST="${TARGET_HOME}/.gemini/config/rules/craft-workflow-guard.md"
  if [[ "${UNINSTALL}" -eq 1 ]]; then
    rm -f "${AGY_DEST}"
    echo "[Google Antigravity] 已移除常驻规则: ${AGY_DEST}"
  else
    mkdir -p "$(dirname "${AGY_DEST}")"
    cp "${AGY_RULE_SRC}" "${AGY_DEST}"
    echo "[Google Antigravity] 已安装 always_on 常驻规则: ${AGY_DEST}"
  fi
fi

if has_platform "codex"; then
  sync_skill "${TARGET_HOME}/.codex/skills/craft-workflow" "OpenAI Codex"
  update_rule_block "${TARGET_HOME}/.codex/AGENTS.md" "OpenAI Codex"
fi

if has_platform "deepseek" || has_platform "dsh"; then
  DSH_ROOT="${DSH_HOME:-${TARGET_HOME}/.dsh}"
  if [[ "${TARGET_HOME}" != "${HOME}" ]]; then DSH_ROOT="${TARGET_HOME}/.dsh"; fi
  sync_skill "${DSH_ROOT}/skills/craft-workflow" "DeepSeek Harness"
  update_rule_block "${DSH_ROOT}/AGENTS.md" "DeepSeek Harness"
fi

if has_platform "claude"; then
  sync_skill "${TARGET_HOME}/.claude/skills/craft-workflow" "Claude Code"
  update_rule_block "${TARGET_HOME}/.claude/CLAUDE.md" "Claude Code"
fi

if has_platform "opencode"; then
  sync_skill "${TARGET_HOME}/.config/opencode/skills/craft-workflow" "OpenCode"
  update_rule_block "${TARGET_HOME}/.config/opencode/AGENTS.md" "OpenCode"
fi

echo "=== 执行完成（新开 AI 会话即可自动生效） ==="
