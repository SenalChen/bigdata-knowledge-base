# 02 Partition 与 Replication

## 本节目标

区分横向扩展和容错的两个基本手段，并理解它们为什么会同时影响顺序、热点和故障恢复。

> 检索关键词：Partition、Sharding、Replica、Replication Factor、Leader、Follower、ISR、分区键、热点、局部顺序

## 先确定讨论对象

“Partition”在不同系统中不是完全相同的东西：

| 系统 | Partition 表示什么 | 主要用途 |
|---|---|---|
| Kafka | 一个 Topic 中独立、有序、追加写入的日志分片 | 扩展吞吐、保存分区内顺序、分配消费并行度 |
| 数据库 | 一张逻辑表按范围、哈希或列表拆分出的数据子集 | 数据裁剪、管理和水平扩展 |
| Spark | 一个 Task 在一个阶段中处理的最小数据切片 | 计算并行度和数据局部性 |

本篇后续默认讨论 Kafka Partition。它不是一台服务器，也不是一个副本。

## 1. Partition：把不同数据拆开

Partition 将一份逻辑数据按规则分布到多个单元。它主要解决容量、吞吐和并行度问题。

```text
事件流
 ├─ key=A → Partition 0
 ├─ key=B → Partition 1
 └─ key=C → Partition 2
```

分区的收益是并行处理；代价是跨分区顺序、聚合和重新分布更复杂。分区键决定数据落点，也决定局部顺序和热点风险。

## 2. Replication：把同一份数据复制

Replication 为同一分区保留多个副本，主要解决节点故障后的可用性和数据耐久性问题。

```text
Partition 0
 ├─ Replica A：Leader
 ├─ Replica B：Follower
 └─ Replica C：Follower
```

复制的代价是额外存储、网络传输、同步等待以及副本状态判断。复制因子只表示副本目标数量，不直接说明一次写入得到了多少副本确认。

- Replica：某个 Partition 的一份数据副本。
- Replication Factor：该 Partition 计划保存的副本总数，包含 Leader 自己。
- Leader Replica：当前负责该 Partition 读写请求的副本。
- Follower Replica：从 Leader 拉取数据的其他副本。
- ISR：当前与 Leader 保持足够同步的一组 Replica，是运行时集合，不是新的副本类型。

## 3. 核心对比

| 维度 | Partition | Replication |
|---|---|---|
| 数据关系 | 不同数据拆开 | 同一数据复制 |
| 首要目标 | 扩展容量和并行度 | 容错和耐久性 |
| 主要设计点 | 分区键、均衡、顺序 | 同步、确认、选主 |
| 常见风险 | 热点、跨分区操作 | 副本落后、脑裂、写入延迟 |

## 4. 分区键、顺序和热点

同一业务键进入同一 Kafka Partition，才能利用分区内顺序。若用 `city_id` 分区，城市内部事件容易按序处理，但超大城市可能形成热点。若随机分区，写入更均衡，却失去同一城市的局部顺序。

设计分区键时同时回答：

- 需要保证哪个实体的顺序？
- 数据量是否均匀？
- 将来如何扩容？
- 下游聚合是否需要重新 Shuffle？

## 5. 只认识 ISR，不展开协议

Kafka 用 ISR 表示当前与 Leader 保持足够同步、可参与可靠性判断的一组副本。它不是固定副本列表，也不等于所有 Replica。ISR 如何变化、如何影响写入，可通过[分区、副本与写入确认实验](../02_Kafka/实验手册/02_分区副本与写入确认实验.md)观察。

## 6. 输出任务

1. 用自己的业务事件设计两个分区键，分别说明顺序收益和热点风险。
2. 画出 3 个 Partition、每个 3 个 Replica 在 3 个 Broker 上的可能分布。
3. 写一句话区分“分区数量”和“副本因子”。

## 实验待验证问题

- 创建多分区 Topic 后，Leader 和 Replica 如何分布？
- 停止一个 Follower 后，Replica 列表与 ISR 是否相同？
- 停止 Leader 后，新的 Leader 从哪里产生？
