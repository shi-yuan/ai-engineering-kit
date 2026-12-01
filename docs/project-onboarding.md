# 项目接入指南

## 一、推荐目录

例如：

```text
xyy-pop/
├── AGENTS.md
├── .agent-env.md
├── CLAUDE.md
├── CODEBUDDY.md
├── CODEX.md
├── xyy-pop-core/
├── xyy-pop-business/
└── openspec/
    ├── config.yaml
    ├── agent/
    │   ├── project-rules.md
    │   └── skills/
    │       └── manifest.yaml
    ├── rules/
    ├── project-context/
    └── changes/
```

OpenSpec 可以是独立 Git 仓库。

但是 Agent Workspace 必须打开：

```text
xyy-pop/
```

不得只打开：

```text
xyy-pop/openspec/
```

原因：

> Agent 的代码搜索边界必须覆盖所有相关业务仓库。

## 二、创建 .agent-env.md

项目根目录创建：

```text
.agent-env.md
```

内容：

```text
AI_ENGINEERING_KIT_VERSION=1.2.0
AI_ENGINEERING_KIT_HOME=<ai-engineering-kit 仓库绝对路径>
WORKSPACE_ROOT=.
OPEN_SPEC_ROOT=./openspec
AGENT_SKILLS_ROOT=./openspec/agent/skills
AGENT_CUSTOM_SKILLS_ROOT=./openspec/agent/custom-skills
```

如果 `openspec/` 是独立 Git 仓库，也建议将它放在聚合根目录下，保持 `OPEN_SPEC_ROOT=./openspec` 不变。

> `openspec/config.yaml` 由 OpenSpec CLI 初始化生成，再合并 kit 的
> `project-template/openspec-config-fragment.yaml`（context 分层与 Gate 编排段）；
> `AGENTS.base.md` 与模板 `rules/change-gates.md` 都以该文件为 Gate 0 口径来源，
> 接入时不得缺失。推荐直接用 `scripts/setup-agent.ps1` / `setup-agent.sh` 生成上述入口文件。

## 三、创建 AGENTS.md

基于：

```text
AGENTS.base.md
```

创建项目：

```text
AGENTS.md
```

项目 AGENTS.md 可以增加：

- 项目名称
- Workspace 结构
- OpenSpec 路径
- 项目特殊规则入口

不要将所有专项规则复制进 AGENTS.md。

## 四、规则分层

### AGENTS.md

Agent 统一入口和全局执行规则。

### project-rules.md

项目总体工程规则。

例如：

- Java 版本
- Spring Boot 版本
- MyBatis 使用规范
- 金额规则
- 项目模块关系

### rules/

专项规则。

例如：

```text
xyy-pop/
├── AGENTS.md
├── .agent-env.md
├── CLAUDE.md
├── CODEBUDDY.md
├── CODEX.md
├── xyy-pop-core/
├── xyy-pop-business/
└── openspec/
    ├── config.yaml
    ├── agent/
    │   ├── project-rules.md
    │   └── skills/
    │       └── manifest.yaml
    ├── rules/
    ├── project-context/
    └── changes/
```

### project-context/

长期系统事实。

例如：

```text
xyy-pop/
├── AGENTS.md
├── .agent-env.md
├── CLAUDE.md
├── CODEBUDDY.md
├── CODEX.md
├── xyy-pop-core/
├── xyy-pop-business/
└── openspec/
    ├── config.yaml
    ├── agent/
    │   ├── project-rules.md
    │   └── skills/
    │       └── manifest.yaml
    ├── rules/
    ├── project-context/
    └── changes/
```

### changes/<change-id>/

单次变更事实。

## 五、config.yaml

OpenSpec config 应声明：

- 按 L0-L4 分层声明必须读取与按需加载的字段（L0 每次必读；L2/L3 命中才读并登记）
- 必须基于真实代码分析
- 不得猜测
- Proposal 必须覆盖影响范围
- 实现后检查 Context 更新

完整专项规则不要全部写入 config.yaml。

## 六、首次接入步骤

1. 团队统一保存 AI Engineering Kit。
2. Agent 打开项目外层 Workspace。
3. 基于 AGENTS.base.md 创建 AGENTS.md。
4. 创建 .agent-env.md。
5. 完善 `OPEN_SPEC_ROOT/agent/project-rules.md`。
6. 按需增加 rules。
7. 检查 project-context。
8. 选择一个中等复杂度历史需求试点。
9. 人工调用 brownfield-analysis。
10. Review 00-change-analysis.md。
11. 进入 OpenSpec propose。
12. 完成 design-review。
13. 人工 Review。
14. OpenSpec apply。
15. verification（需要容器语义的验证项先走 api-verification 接口实测）。
16. change-review。
17. 人工 Code Review（code-review / sql-review）。
18. context-sync。
19. archive。

V1.2.0 建议人工控制阶段切换，并用 Gate 判断是否允许进入下一阶段；每个 Gate 迁移前执行
`scripts/check-change.ps1 -ChangeId <change-id> -NextGate <gate>`，退出码非 0 不得进入下一 Gate。

执行 `setup-agent` 后，缺失时会自动种入以下通用模板，已有项目文件不会被覆盖：

```text
openspec/rules/change-gates.md
openspec/rules/context-health.md
openspec/rules/database.md
openspec/rules/money.md
openspec/rules/api-compatibility.md
openspec/rules/code-structure.md
openspec/rules/dubbo.md
openspec/rules/feign-rpc.md
openspec/rules/mq.md
openspec/rules/job.md
openspec/rules/redis-cache.md
openspec/rules/transaction-consistency.md
openspec/rules/logging-observability.md
openspec/rules/testing.md
openspec/rules/security-permission.md
openspec/project-context/change-analysis-template.md
openspec/project-context/impact-analysis-guide.md
openspec/project-context/agent-handoff.md
openspec/project-context/module-map.md
openspec/project-context/data-state-registry.md
openspec/project-context/business/business-invariants.md
openspec/project-context/integration/integration-registry-template.md
openspec/project-context/integration/rpc-registry.md
openspec/project-context/integration/mq-registry.md
openspec/project-context/integration/job-registry.md
openspec/project-context/integration/runtime-config-registry.md
openspec/project-context/metrics/ai-engineering-metrics.md
openspec/project-context/runtime-config-template.md
openspec/project-context/system-overview.md
openspec/project-context/architecture.md
openspec/project-context/data-model.md
openspec/agent/project-rules.md
openspec/agent/profiles/（5 个 Agent Profile）
openspec/agent/custom-skills/manifest.yaml
openspec/agent/skills/（Kit 公共 Skill 快照，内容变化时刷新前备份到 agent/skills.backup/）
```

`AGENTS.md` 不在此列：它每次执行都会被 `AGENTS.base.md` + `agent/project-rules.md` 重建，
需要长期保留的手工内容必须包在 `<!-- project-custom:begin -->` 与 `<!-- project-custom:end -->`
之间，重建时原样保留在文件末尾。`CLAUDE.md` / `CODEBUDDY.md` / `CODEX.md` 仅在缺失时创建，已存在则跳过。

日常需求执行步骤、rules / project-context / project-rules 编写建议，参见：

```text
docs/practice-guide.md
docs/kit-discovery.md
```

## 生产化加固

完成首次接入后，建议执行：

```powershell
scripts/lint-kit.ps1
scripts/check-change.ps1 -ChangeId <change-id> -NextGate apply
scripts/change-diff-summary.ps1 -ChangeId <change-id> -ProjectRoot <workspace-root>
```

生产化加固、上下文健康治理、Agent Profile 和度量体系参考：

```text
docs/production-hardening.md
```
