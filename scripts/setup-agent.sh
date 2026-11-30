#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "用法: $0 <project-root> <openspec-root-or-parent>"
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PROJECT_ROOT="$(cd "$1" && pwd)"
OPENSPEC_INPUT="$(cd "$2" && pwd)"

if [ -f "$OPENSPEC_INPUT/config.yaml" ] && [ -d "$OPENSPEC_INPUT/agent" ]; then
  OPEN_SPEC_ROOT="$OPENSPEC_INPUT"
  OPENSPEC_REPO_ROOT="$(cd "$OPEN_SPEC_ROOT/.." && pwd)"
else
  OPENSPEC_REPO_ROOT="$OPENSPEC_INPUT"
  OPEN_SPEC_ROOT="$(cd "$OPENSPEC_REPO_ROOT/openspec" && pwd)"
fi

seed_templates_if_missing() {
  local source_root="$1"
  local target_root="$2"

  if [ ! -d "$source_root" ]; then
    return
  fi

  while IFS= read -r -d '' source_file; do
    local rel_path="${source_file#$source_root/}"
    local target_file="$target_root/$rel_path"
    local target_dir
    target_dir="$(dirname "$target_file")"

    mkdir -p "$target_dir"

    if [ -f "$target_file" ]; then
      echo "Skip existing template: $target_file"
    else
      cp "$source_file" "$target_file"
      echo "Seed template: $target_file"
    fi
  done < <(find "$source_root" -type f -print0)
}

seed_templates_if_missing "$KIT_ROOT/project-template/openspec" "$OPEN_SPEC_ROOT"

PROJECT_RULES="$OPEN_SPEC_ROOT/agent/project-rules.md"
LEGACY_PROJECT_RULES="$OPENSPEC_REPO_ROOT/agent/project-rules.md"
KIT_VERSION="$(tr -d '[:space:]' < "$KIT_ROOT/VERSION")"

if [ ! -f "$PROJECT_RULES" ]; then
  if [ -f "$LEGACY_PROJECT_RULES" ]; then
    PROJECT_RULES="$LEGACY_PROJECT_RULES"
  else
    echo "未找到项目规则文件。请创建 $PROJECT_RULES"
    exit 1
  fi
fi

REL_OPEN_SPEC="$(python3 - "$PROJECT_ROOT" "$OPEN_SPEC_ROOT" <<'PY'
import os, sys
print(os.path.relpath(sys.argv[2], sys.argv[1]).replace("\\", "/"))
PY
)"
REL_SKILLS_ROOT="$REL_OPEN_SPEC/agent/skills"
REL_CUSTOM_SKILLS_ROOT="$REL_OPEN_SPEC/agent/custom-skills"

echo "KitRoot       : $KIT_ROOT"
echo "KitVersion    : $KIT_VERSION"
echo "ProjectRoot   : $PROJECT_ROOT"
echo "OpenSpecInput : $OPENSPEC_INPUT"
echo "OpenSpecRoot  : $REL_OPEN_SPEC"
echo "ProjectRules  : $PROJECT_RULES"
echo "SkillsRoot    : $REL_SKILLS_ROOT"
echo "CustomSkills  : $REL_CUSTOM_SKILLS_ROOT"

# AGENTS.md 每次重建，保留项目手工维护的标记块（取最后一个块，真实块总在文件末尾）
CUSTOM_BLOCK=""
if [ -f "$PROJECT_ROOT/AGENTS.md" ]; then
  CUSTOM_BLOCK=$(awk '
    /<!-- project-custom:begin -->/ { buf = ""; flag = 1 }
    flag { buf = buf $0 "\n" }
    /<!-- project-custom:end -->/ { flag = 0; last = buf }
    END { printf "%s", last }
  ' "$PROJECT_ROOT/AGENTS.md")
fi

{
  cat "$KIT_ROOT/AGENTS.base.md"
  printf '\n\n---\n\n# 项目专属规则\n\n'
  printf '> 以下内容由项目 OpenSpec 的 `agent/project-rules.md` 合并生成。\n'
  printf '> 请勿直接修改聚合目录中的 AGENTS.md；应修改源文件后重新执行 setup-agent。\n'
  printf '> 需要长期保留的手工内容请包在 project-custom 的 begin/end HTML 注释标记之间（写法见 ai-engineering-kit 的 docs/project-onboarding.md），重建时原样保留在文件末尾。\n\n'
  cat "$PROJECT_RULES"
  if [ -n "$CUSTOM_BLOCK" ]; then
    printf '\n---\n\n%s\n' "$CUSTOM_BLOCK"
  fi
} > "$PROJECT_ROOT/AGENTS.md"

for adapter in CLAUDE.md CODEBUDDY.md CODEX.md; do
  if [ -f "$PROJECT_ROOT/$adapter" ]; then
    echo "Adapter exists, skip overwrite (delete it manually to refresh from Kit): $adapter"
  else
    cp "$KIT_ROOT/adapters/$adapter" "$PROJECT_ROOT/$adapter"
    echo "Adapter created: $adapter"
  fi
done

mkdir -p "$OPEN_SPEC_ROOT/agent/custom-skills"
SKILLS_TARGET="$OPEN_SPEC_ROOT/agent/skills"
KIT_SKILLS="$KIT_ROOT/skills"
# 内容未变时跳过备份与重建，避免每次运行都堆积一份相同的 skills.backup；
# 无 diff 命令时退化为总是备份。
SKILLS_STALE=1
if [ -d "$SKILLS_TARGET" ] && command -v diff >/dev/null 2>&1 && diff -rq "$KIT_SKILLS" "$SKILLS_TARGET" >/dev/null 2>&1; then
  SKILLS_STALE=0
fi
if [ "$SKILLS_STALE" -eq 1 ]; then
  if [ -d "$SKILLS_TARGET" ]; then
    BACKUP_ROOT="$OPEN_SPEC_ROOT/agent/skills.backup"
    BACKUP_PATH="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$BACKUP_ROOT"
    cp -R "$SKILLS_TARGET" "$BACKUP_PATH"
    echo "Backup existing public skills before refresh: $BACKUP_PATH"
  fi
  rm -rf "$SKILLS_TARGET"
  mkdir -p "$SKILLS_TARGET"
  cp -R "$KIT_ROOT/skills/." "$SKILLS_TARGET/"
else
  echo "Public skills unchanged, skip backup and refresh"
fi

cat > "$PROJECT_ROOT/.agent-env.md" <<EOF
# Agent Environment

AI_ENGINEERING_KIT_VERSION=$KIT_VERSION
AI_ENGINEERING_KIT_HOME=$KIT_ROOT
WORKSPACE_ROOT=.
OPEN_SPEC_ROOT=$REL_OPEN_SPEC
AGENT_SKILLS_ROOT=$REL_SKILLS_ROOT
AGENT_CUSTOM_SKILLS_ROOT=$REL_CUSTOM_SKILLS_ROOT

> 本文件由 ai-engineering-kit 生成。
> 不要手工修改；修改源配置后重新执行 setup-agent。
EOF

echo
echo "Agent workspace setup completed."
echo "请从以下聚合目录启动 Agent:"
echo "  $PROJECT_ROOT"
