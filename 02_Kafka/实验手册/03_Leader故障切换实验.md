# 03 Leader 故障切换实验

## 实验目标

观察一个 Partition 的 Leader 故障后如何重新选主，并区分数据面 Leader 与 KRaft Controller。

概念前置：[Kafka 核心机制词典](../01_Kafka核心机制词典.md)。

## 1. 保存故障前状态

```powershell
docker exec w37-kafka-1 /opt/kafka/bin/kafka-topics.sh `
  --bootstrap-server w37-kafka-1:19092 `
  --describe `
  --topic reliability-lab
```

选择一个当前 Leader 为 2 的 Partition，记录它的 Partition 编号、Leader、Replicas 和 ISR。这样下面的命令可以固定停止 `w37-kafka-2`，避免误停观察目标之外的节点。

## 2. 写出预期

执行前回答：

- 该 Partition 的哪些 ISR 成员有资格成为新 Leader？
- Leader 停止后 Replica 列表会不会改变？
- 三个节点同时承担 Controller 角色时，停止一个节点是否仍保有多数派？

## 3. 停止目标 Leader

停止刚才记录的 Leader：

```powershell
docker stop w37-kafka-2
```

从仍在运行的任一 Broker 查询：

```powershell
docker exec w37-kafka-1 /opt/kafka/bin/kafka-topics.sh `
  --bootstrap-server w37-kafka-1:19092 `
  --describe `
  --topic reliability-lab
```

## 4. 验证读写

```powershell
"after-leader-failure" | docker exec -i w37-kafka-3 `
  /opt/kafka/bin/kafka-console-producer.sh `
  --bootstrap-server w37-kafka-3:19092 `
  --topic reliability-lab `
  --producer-property acks=all
```

保存客户端是否短暂报错、最终是否成功以及 Topic 描述的变化。

## 5. 恢复节点

```powershell
docker start w37-kafka-2
```

等待 ISR 恢复后再次描述 Topic。原 Leader 重启后不一定立即重新成为 Leader，不要把“恢复副本”和“恢复原 Leader 身份”混为一谈。

## 6. 故障时间线

```markdown
- T0 故障前 Leader/ISR：
- T1 停止容器：
- T2 第一次观察到客户端异常：
- T3 新 Leader 出现：
- T4 写入恢复：
- T5 旧节点重新加入 ISR：
- 总恢复时间：
```

## 本实验没有证明什么

- 单次本地实验不能代表生产 SLA。
- 正常选主成功不能证明允许落后副本选主是安全的。
- 数据 Partition Leader 的切换不能替代对 Controller Quorum 的理解。
