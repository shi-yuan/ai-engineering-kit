# 00-change-analysis 模板

## 使用规则

> 本项目若已有 `openspec/project-context/change-analysis-template.md`，以项目模板为准；本文件仅作为项目未登记模板时的兜底，两者内容需保持一致。

历史功能修改必须先完成本模板，再进入 Proposal、Design 或 Apply。本文档是模板，不记录单次需求结论；每个变更应复制到 `openspec/changes/<change-id>/00-change-analysis.md` 后填写。

分析必须区分：

- 已确认事实：来自真实代码、Mapper、DDL、配置、运行环境证据或已确认文档。
- 合理推断：由调用链、数据流、状态变化、上下游关系推得，但尚未被运行态或完整链路验证。
- 待确认问题：需要业务方、生产配置、真实库、MQ 控制台、RPC 注册中心、外部系统或历史负责人确认。

不得只根据类名、方法名、字段名、单个 SQL 或局部代码确认业务语义。

## 模板

```markdown
# 00-change-analysis: <change-id>

## 需求原文

<粘贴用户原始需求，不要改写。>

## 需求分类

- 类型：A 全新独立功能 / B 历史功能增强 / C 高风险核心变更
- 分类依据：
- 是否允许简化 Gate：
- 人工豁免记录：

## 变更目标

- 要解决的问题：
- 明确目标：
- 非目标：

## 分析边界

- Workspace：
- 涉及仓库/模块：
- 涉及业务域：
- 涉及接口：
- 涉及表：
- 涉及 RPC：
- 涉及 MQ：
- 涉及 Job：
- 涉及缓存/配置：
- 涉及外部系统：

## 已读上下文

> 按 `rules/context-health.md` 的 L0-L4 分层登记。每行冒号后必填：已读的写“已读”，未读的写“不适用 + 理由”，不得留空、不得删行。

L0（每次必读）：

- AGENTS.md：
- .agent-env.md：
- openspec/config.yaml：
- openspec/agent/project-rules.md：
- openspec/rules/change-gates.md：
- openspec/rules/context-health.md：

L3（`rules/` 内全部规则，按 `change-gates.md`「规则索引」判定命中）：

- openspec/rules/api-compatibility.md：
- openspec/rules/change-gates.md：
- openspec/rules/code-structure.md：
- openspec/rules/context-health.md：
- openspec/rules/database.md：
- openspec/rules/dubbo.md：
- openspec/rules/feign-rpc.md：
- openspec/rules/job.md：
- openspec/rules/logging-observability.md：
- openspec/rules/money.md：
- openspec/rules/mq.md：
- openspec/rules/redis-cache.md：
- openspec/rules/security-permission.md：
- openspec/rules/testing.md：
- openspec/rules/transaction-consistency.md：

L2（`project-context/` 中 config.yaml 登记的命中条目）：

- 已读：
- 未读（不适用 + 理由）：

L4（按需定向检索）：

- 既有关联 change：
- 业务代码搜索范围：

## 已确认事实

### 业务事实

- 

### 代码事实

| 类型 | 文件/接口 | 方法/路径 | 作用 | 证据 |
|---|---|---|---|---|
| 入口 | | | | |
| Service | | | | |
| DAO/Mapper | | | | |
| Adapter/Client | | | | |
| 回调/Listener | | | | |
| Job | | | | |

### 数据库事实

| 表 | 字段 | 用途 | 查询条件 | 更新条件 | 索引/唯一键 | 证据 |
|---|---|---|---|---|---|---|
| | | | | | | |

### 分布式事实

- RPC：
- MQ：
- Job：
- Redis/Cache：
- 配置中心：
- 外部系统：

## 合理推断

- 

## 待确认问题

| 问题 | 为什么必须确认 | 确认对象 | 阻塞阶段 | Owner |
|---|---|---|---|---|
| | | | | |

## 业务入口

| 入口类型 | 文件/接口 | 方法/路径 | 入参 | 调用方 | 备注 |
|---|---|---|---|---|---|
| HTTP | | | | | |
| RPC | | | | | |
| MQ Consumer | | | | | |
| Job | | | | | |
| 回调/Listener | | | | | |

## 正向调用链

```text
入口
  -> API/Controller/Consumer/Job
  -> Service/Domain/Manager
  -> DAO/Mapper/RPC/MQ/Cache
  -> 外部系统
```

## 反向调用关系

- 谁调用当前接口：
- 谁消费当前消息：
- 谁读取当前表：
- 谁更新当前表：
- 谁依赖当前状态：
- 谁依赖当前回调或事件：

## 数据流

```text
业务请求/事件
  -> 入参校验
  -> 业务键生成/查询
  -> 本地落表
  -> 外部调用/异步消息
  -> 回调/查询/补偿
  -> 本地状态更新
  -> 下游通知
  -> 管理端/报表/对账
```

## 状态机

| 对象 | 当前状态 | 触发条件 | 目标状态 | 是否可逆 | 保护条件 | 风险 |
|---|---|---|---|---|---|---|
| | | | | | | |

## 金额/数量/权限影响

- 金额或数量字段：
- 内部单位：
- 外部单位：
- 转换位置：
- 舍入规则：
- 边界值：
- 权限/租户/组织隔离：
- 历史数据兼容：

## 业务键与幂等

- 业务单号/业务键：
- 平台内部单号：
- 外部系统单号：
- 请求幂等键：
- 回调幂等键：
- 消息幂等键：
- 重复请求语义：
- 重复回调语义：
- 重复消费语义：

## 数据库影响

- 新增表/字段：
- 修改表/字段：
- 新增/修改 SQL：
- 查询条件变化：
- 更新条件变化：
- 索引影响：
- 历史数据：
- 迁移/回滚：
- 性能风险：

## RPC 影响

- Provider：
- Consumer：
- API 兼容性：
- version/group：
- 超时/重试：
- Workspace 外调用方待确认：

## MQ 影响

- Topic：
- Producer：
- Consumer：
- Group：
- Tag：
- 消息体：
- 幂等：
- 重试：
- 老消息兼容：

## Job/补偿/报表影响

- 定时任务：
- 补偿任务：
- 主动查询：
- 报表/导出：
- 对账/校验：
- 告警：

## 事务与一致性

- 事务边界：
- 外部调用时机：
- MQ 发送时机：
- Redis/分布式锁：
- 状态 CAS：
- 失败补偿：
- 最终一致收敛路径：

## 上下游影响

- 上游系统：
- 下游系统：
- 管理后台：
- 报表/BI：
- 外部系统：
- 运营/客服/财务等人工流程：

## 历史兼容

- 历史状态：
- 历史空值：
- 历史临时逻辑：
- 已注释 Job/Controller 是否相关：
- 老版本消息/API 兼容：
- 灰度期间新旧逻辑共存：

## 风险评估

| 风险 | 影响 | 触发条件 | 规避方案 | 验证方式 |
|---|---|---|---|---|
| 数据错误 | | | | |
| 重复执行 | | | | |
| 兼容性破坏 | | | | |
| 对账/报表差异 | | | | |
| 外部依赖异常 | | | | |

## Proposal 建议范围

- 应纳入：
- 不应纳入：
- 必须 Review 的设计点：
- 必须人工确认的问题：

## Verification 建议

- 编译：
- 单元测试：
- 集成/联调：
- SQL 验证：
- RPC 验证：
- MQ 验证：
- Job 验证：
- 回归场景：
- 无法验证项：

## Gate 1 结论

- 是否建议进入 OpenSpec propose：
- 阻塞问题：
- 非阻塞风险：
- 高风险核心变更附加 Review：
```

## 通过标准

完成的 `00-change-analysis.md` 必须满足：

- 至少覆盖一个完整正向调用链和一个反向影响分析。
- 涉及高风险核心动作时必须写清业务不变量、单位、幂等键、状态保护和失败收敛。
- 涉及数据库时必须列出表、字段、查询条件、更新条件和索引影响。
- 涉及 RPC/MQ/Job 时必须列出 Provider/Consumer、Producer/Consumer 或任务入口。
- 待确认问题不能被写入 Proposal 作为已确定设计前提。
