# 01 Kafka 核心机制词典

> 检索关键词：Record、Topic、Partition、Key、Offset、Broker、Leader、Follower、Replica、ISR、High Watermark、LEO、ACK、min.insync.replicas、Consumer Group、KRaft Controller

## 0. Kafka 是什么

Kafka 是分布式事件流平台。对本节点最重要的理解是：Producer 把 Record 追加到 Topic 的某个 Partition Log，Broker 保存并复制这些日志，Consumer 按 Offset 拉取记录。

Kafka 保证的是明确范围内的日志存储、顺序、复制和处理语义，不自动保证业务数据库、缓存、支付接口等外部系统的一致性。

## 1. 数据对象

### 1.1 Record

Kafka 中的一条事件记录，通常包含 Key、Value、Timestamp 和 Headers。Kafka 不理解 Value 中的订单或支付业务含义。

- 解决：传递一个不可变事件记录。
- 不保证：Value 正确、同一业务事件只发送一次、下游只产生一次副作用。

### 1.2 Topic

一类事件流的逻辑名称，例如 `order-events`。Topic 由一个或多个 Partition 组成。

- 解决：按业务用途组织、配置和订阅事件。
- 不等于：一台 Broker、一个文件或一个 Consumer Group。

### 1.3 Partition

Topic 中独立、有序、只能追加的日志分片。每个 Partition 有自己的 Offset 序列、Leader 和 Replica 集合。

- 解决：水平扩展存储和吞吐；提供分区内顺序。
- 不保证：跨 Partition 全局顺序。
- 关键影响：Partition 数量通常决定单个 Consumer Group 的最大有效并行度上限。

### 1.4 Key

Producer 用 Key 参与选择 Partition。相同 Key 通常会被路由到同一 Partition，前提是 Partition 数量和分区策略没有造成重新映射。

- 解决：让同一业务实体获得局部顺序或数据局部性。
- 风险：低基数或倾斜 Key 会形成热点。
- 不等于：消息唯一 ID。相同 Key 可以对应多条合法事件。

### 1.5 Offset

Record 在一个 Partition 中的位置编号。Offset 只在当前 Partition 内有意义。

- 解决：定位、读取、恢复和重放日志。
- 不等于：业务事件 ID、全局时间或“处理成功”标志。

## 2. 存储与复制对象

### 2.1 Broker

运行 Kafka 服务、保存 Partition Replica 并响应客户端请求的节点。一个 Broker 可以同时保存多个 Topic 的多个 Replica。

### 2.2 Replica 与 Replication Factor

Replica 是某个 Partition 的一份副本；Replication Factor 是该 Partition 计划拥有的副本总数，包含 Leader。

```text
Topic order-events / Partition 0 / RF=3
  Broker 1：Leader Replica
  Broker 2：Follower Replica
  Broker 3：Follower Replica
```

Replication Factor 描述副本配置，不代表每次写入都等待三个节点确认。

### 2.3 Partition Leader

当前负责一个 Partition 客户端读写请求的 Replica。Producer 需要把记录发送给目标 Partition 的 Leader；Follower 从 Leader 获取数据。

- 解决：为单个 Partition 提供明确的写入顺序和协调者。
- 不等于：KRaft Controller Leader。
- 故障：Leader 不可用后，控制面需要选择新的合法 Leader。

### 2.4 Follower

不直接承担该 Partition 正常客户端写入的副本，从 Leader 获取数据并维护自己的日志副本。Follower 是否足够同步会影响它能否留在 ISR 中。

### 2.5 ISR

In-Sync Replicas，当前与 Leader 保持在 Kafka 规定同步条件内的 Replica 集合。ISR 包含 Leader，且会随副本延迟、故障和恢复动态变化。

- Replica 列表：配置上有哪些副本。
- ISR：当前哪些副本足够同步。
- 关键用途：写入确认条件、安全选主和可靠性判断。
- 不等于：Controller Quorum，也不等于必须逐个同步刷盘的所有 Replica。

### 2.6 LEO 与 High Watermark

- Log End Offset（LEO）：某个 Replica 当前日志末端的下一位置。不同 Replica 的 LEO 可以暂时不同。
- High Watermark（HW）：消费者可见的已提交边界；通常只有复制达到要求的记录才会推进该边界。

不要把 HW、LEO、Consumer Position 和 Committed Offset 混在一起：前两者属于 Broker 日志复制状态，后两者属于 Consumer 读取进度。

## 3. 写入确认

### 3.1 `acks`

Producer 用它规定一次发送在什么确认条件下被视为成功：

- `acks=0`：不等待 Broker 确认，延迟低但客户端无法获知写入失败。
- `acks=1`：Leader 接收后确认；若其他副本尚未复制而 Leader 丢失，存在数据丢失风险。
- `acks=all`：Leader 等待当前要求的 ISR 条件满足后确认。

`acks=all` 不应解释成“等待所有配置 Replica”。

### 3.2 `min.insync.replicas`

Topic 或 Broker 的最小同步副本要求。当 Producer 使用 `acks=all` 且 ISR 数量低于该值时，Broker 会拒绝写入，以降低在副本不足时继续写导致的数据风险。

它体现的是取舍：

- 要求更高：更重视数据可靠性，但故障时更可能拒绝写入。
- 要求更低：更容易保持写入可用，但故障叠加时风险更高。

对应实验：[分区、副本与写入确认实验](实验手册/02_分区副本与写入确认实验.md)。

## 4. 消费对象

### 4.1 Consumer Group

一组以相同 `group.id` 协作消费 Topic 的 Consumer。同一 Group 内，一个 Partition 在同一时刻通常只分配给一个 Consumer；不同 Group 可以独立读取同一份消息。

- 解决：组内并行处理和故障接管。
- 不保证：业务副作用自动幂等。
- 并行度边界：Consumer 数量超过 Partition 数量时，多出的 Consumer 没有 Partition 可处理。

### 4.2 Consumer Position 与 Committed Offset

- Position：当前 Consumer 会话下一次准备读取的位置，会随 `poll` 推进。
- Committed Offset：Group 持久保存的恢复位置，重启或 Rebalance 后用于继续消费。

业务处理完成与 Offset 提交不是同一个原子动作时，会出现丢失或重复窗口。

对应实验：[Offset 重放与重复消费实验](实验手册/04_Offset重放与重复消费实验.md)。

### 4.3 Rebalance

Consumer Group 成员、订阅 Topic 或 Partition 数量变化时，协调器重新分配 Partition 的过程。Rebalance 期间可能暂停处理；错误的 Offset 和业务状态管理也可能放大重复处理。

## 5. Producer 幂等与 Kafka 事务

### 5.1 Producer 幂等

通过 Producer ID、序列号和 Broker 端校验，避免符合协议条件的发送重试在 Partition Log 中写成重复记录。

- 覆盖：Producer 到 Kafka 的特定重试重复。
- 不覆盖：应用主动发送两次、跨 Producer 会话的业务重复、Consumer 数据库副作用。

### 5.2 Kafka 事务

将 Kafka 内部多条消息写入和相关 Consumer Offset 作为一个事务提交或中止；消费者需要采用相应隔离级别才能只读取已提交事务数据。

- 适合：Kafka → 处理 → Kafka。
- 不自动覆盖：MySQL、PostgreSQL、Redis、支付或短信 HTTP 接口。

## 6. 控制面对象

### 6.1 KRaft Controller

Controller 管理集群元数据，例如 Broker 注册、Topic/Partition 元数据和 Leader 变更。多个 Controller 通过 KRaft Quorum 维护元数据一致性。

### 6.2 两种 Leader

| 名称 | 负责什么 | 数量特征 |
|---|---|---|
| Partition Leader | 一个数据 Partition 的读写和副本协调 | 每个 Partition 各有一个 |
| Active Controller / KRaft Leader | 集群元数据与控制面决策 | Controller Quorum 中有一个当前 Leader |

一个 Kafka 进程在学习环境中可以同时承担 Broker 和 Controller 角色，但角色概念仍然不同。

## 7. Kafka 与数据库机制的关系

| Kafka 概念 | 最接近的通用问题 | 不能直接等同于 |
|---|---|---|
| Partition Log | 追加日志、持久事件记录 | 数据库 WAL |
| Replica / ISR | 副本复制和同步状态 | 数据库事务 |
| Offset | 日志位置、消费进度 | Checkpoint 完整状态快照 |
| Producer 幂等 | 发送协议中的重复抑制 | 业务幂等 |
| Kafka 事务 | Kafka 内部原子提交 | 跨数据库分布式事务 |
| KRaft Quorum | 集群元数据共识 | Topic 数据副本 ISR |

## 8. 常见错误表述

- 错：“Kafka 用 WAL 保证数据库一致性。”  
  对：Kafka 以 Partition Log 保存消息；它与 WAL 共享追加和重放思想，但职责不同。
- 错：“副本因子为 3，所以 `acks=all` 一定等待 3 个副本。”  
  对：确认条件还取决于 ISR 和最小同步副本配置。
- 错：“Offset 提交了，业务就一定成功。”  
  对：Offset 是消费进度；业务结果属于外部系统状态。
- 错：“开启 Producer 幂等就不会重复消费。”  
  对：Producer 幂等不覆盖 Consumer 业务副作用。
- 错：“Kafka Exactly-once 保证所有系统只执行一次。”  
  对：必须明确 Kafka 事务边界，外部系统需要额外方案。

## 9. 官方资料

- [Kafka 4.0 Design](https://kafka.apache.org/40/design/design/)
- [Kafka 4.0 Producer Configs](https://kafka.apache.org/40/configuration/producer-configs/)
- [Kafka 4.0 Consumer Configs](https://kafka.apache.org/40/configuration/consumer-configs/)
- [Kafka 4.0 KRaft](https://kafka.apache.org/40/operations/kraft/)

