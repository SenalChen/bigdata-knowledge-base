# 04 Offset 重放与重复消费实验

## 实验目标

观察 Consumer Group 的已提交 Offset，执行重置和重放，并用结果说明 At-least-once 为什么需要业务幂等。

概念前置：[存储恢复与消息语义词典](../../01_分布式系统/04_存储恢复与消息语义词典.md)。

## 1. 准备专用 Topic

```powershell
docker exec w37-kafka-1 /opt/kafka/bin/kafka-topics.sh `
  --bootstrap-server w37-kafka-1:19092 `
  --create `
  --if-not-exists `
  --topic offset-lab `
  --partitions 1 `
  --replication-factor 3 `
  --config min.insync.replicas=2
```

```powershell
1..10 | ForEach-Object { "order-$($_):created" } | docker exec -i w37-kafka-1 `
  /opt/kafka/bin/kafka-console-producer.sh `
  --bootstrap-server w37-kafka-1:19092 `
  --topic offset-lab `
  --producer-property acks=all
```

## 2. 用 Group 消费并提交进度

```powershell
docker exec w37-kafka-1 /opt/kafka/bin/kafka-console-consumer.sh `
  --bootstrap-server w37-kafka-1:19092 `
  --topic offset-lab `
  --group offset-lab-group `
  --from-beginning `
  --max-messages 10
```

```powershell
docker exec w37-kafka-1 /opt/kafka/bin/kafka-consumer-groups.sh `
  --bootstrap-server w37-kafka-1:19092 `
  --describe `
  --group offset-lab-group
```

记录 `CURRENT-OFFSET`、`LOG-END-OFFSET` 和 `LAG`。

## 3. 重置并重放

确保同一 Group 没有正在运行的消费者：

```powershell
docker exec w37-kafka-1 /opt/kafka/bin/kafka-consumer-groups.sh `
  --bootstrap-server w37-kafka-1:19092 `
  --group offset-lab-group `
  --topic offset-lab `
  --reset-offsets `
  --to-earliest `
  --execute
```

再次运行同一 Group 的消费者。预期 10 条消息重新出现。

## 4. 重复副作用推演

假设每条 `order-N:created` 都会执行“订单计数 +1”：

| 阶段 | Kafka 中的消息数 | 消费执行次数 | 无幂等计数 | 以订单 ID 幂等后的计数 |
|---|---:|---:|---:|---:|
| 首次消费 | 10 | 10 | 10 | 10 |
| 重置后重放 | 10 | 再执行 10 | 20 | 10 |

Kafka 重放本身没有错误；错误来自业务将重复处理误当成新的业务事实。

## 5. 必须形成的结论

- Offset 是恢复位置，不是业务唯一标识。
- 重置 Offset 会让已有消息再次被处理。
- 至少一次交付把“不丢”的代价转化为“可能重复”。
- 业务幂等需要稳定事件 ID 或业务键，以及明确的存储和原子边界。

## 本实验没有证明什么

- 没有实现数据库级 Inbox 或唯一索引。
- 没有证明所有外部副作用都能天然幂等。
- 没有证明 Kafka 内部事务可以覆盖外部数据库。

