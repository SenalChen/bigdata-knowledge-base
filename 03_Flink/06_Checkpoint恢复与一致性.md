# 06 Checkpoint、恢复与一致性

## 只保存计数为什么不够

计数状态和输入位置必须对应。如果状态已包含 e1～e10，却从 e8 继续读取，e8～e10 就可能重复贡献；如果只保存到 e7 的状态，却从 e11 开始，则 e8～e10 没有贡献。

Checkpoint 为作业保存一致的分布式恢复基线，包括相关算子状态、Source 读取位置和元数据等。它不是结果表备份，也不是简单提交 Kafka Offset。故障后恢复状态并从对应位置重放，需要输入仍可读取和快照仍可访问。[Checkpoint 原理与前提](https://nightlies.apache.org/flink/flink-docs-release-2.2/docs/dev/datastream/fault-tolerance/checkpointing/)

## Barrier、Watermark 与快照

| 对象 | 标记什么 | 用来做什么 |
|---|---|---|
| Watermark | 事件时间进度 | 推进窗口和事件时间 Timer |
| Checkpoint Barrier | 某次快照的记录边界 | 协调各算子形成一致恢复基线 |
| Checkpoint ID | 一次快照身份 | 关联本次快照的状态与完成情况 |

理解对齐快照时，可以把 Barrier 看成沿输入流传播的标记；多输入算子需要对齐同一快照的边界。实际状态持久化可异步执行，不等于作业同时停在同一墙上时刻。非对齐快照还会保存相关在途数据，这属于后续实战的扩展主题。[有状态处理与 Barrier](https://nightlies.apache.org/flink/flink-docs-release-2.2/docs/concepts/stateful-stream-processing/)

## 手算一次恢复

教学中“next=11”只表示下一条读取 e11，不用于代替真实 Kafka Offset 约定：

```text
成功快照 C1：A 区域累计状态 count=10；下一条输入为 e11
继续处理：e11、e12，运行状态变成 12
在 C2 成功前发生故障
恢复 C1：运行状态回到 10；重新读取 e11、e12
再次累计：状态最终为 12
```

e11、e12 执行了两次，但第一次的快照后状态被回滚，最终状态只保留一次有效贡献。这里用累计状态隔离演示恢复原理；一分钟窗口还需结合其生命周期和迟到规则。

## Exactly-once 的三层边界

| 层次 | 需要判断什么 |
|---|---|
| 逻辑输入 | Producer 是否把同一业务事件主动发送成两条记录？这需要业务去重 |
| Flink 管理状态 | 恢复后每条输入对最终状态是否只贡献一次？依赖快照、重放与计算逻辑 |
| 外部副作用 | 数据库写入、HTTP 调用是否已执行且无法随快照回滚？需 Sink 协议或业务幂等 |

上例如果第一次处理 e11 时已执行一次 HTTP 扣款，恢复状态不会自动退还该扣款，重放还可能再次调用。Print Sink 同样可能打印重复输出。

本项目按窗口唯一键覆盖写完整计数，目标是幂等最终结果。它不代表物理写入只发生一次；若允许更新结果乱序抵达，还要防止旧计数覆盖新计数。端到端事务语义需核实具体 Source、Sink、外部系统和提交协议。[Kafka Sink 语义](https://nightlies.apache.org/flink/flink-docs-release-2.2/docs/connectors/datastream/kafka/)

## Checkpoint 与 Savepoint

Checkpoint 主要服务自动故障恢复，由 Flink 管理生命周期；Savepoint 主要服务计划内停止、迁移或升级，由使用者管理。二者都可包含状态，不能简单说一个自动、一个手动就忽略保留与兼容性。

升级恢复还需核实稳定算子 UID、状态数据类型/序列化器、最大并行度及拓扑改动等兼容条件；存在 Savepoint 不保证任意修改都能恢复。[官方对比](https://nightlies.apache.org/flink/flink-docs-release-2.2/docs/ops/state/checkpoints_vs_savepoints/)

## 自测与参考答案

1. 为什么不能只恢复 Kafka 已提交的 Offset？——它不包含与之匹配的全部计算状态；从快照恢复应使用其保存的 Source 状态。
2. 上例 e11 执行两次，最终 count=12，是否违反状态 Exactly-once？——不必然，Exactly-once 不等于用户函数物理上只被调用一次。
3. 成功 Checkpoint 是否覆盖外部 HTTP 扣款？——不会自动覆盖，外部副作用需自己的幂等或事务协作机制。

下一篇：[SQL、接入与反压](07_SQL接入与反压.md)。
