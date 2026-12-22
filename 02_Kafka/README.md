# 02 Kafka

> 返回总览：[00_知识库总览.md](../00_知识库总览.md) · 前置理论：[01_分布式系统](../01_分布式系统/README.md)

本专题整理 Kafka 核心机制、跨系统一致性方案、易混概念对比、典型故障链路、核心问答与专题总结、可靠性系统设计案例以及本地三节点验证实验。

## 一、核心知识文档

| 序号 | 文档 | 核心内容 |
|---:|---|---|
| 01 | [Kafka 核心机制词典](01_Kafka核心机制词典.md) | Record、Topic、Partition Log、Key、Offset、Leader/Follower、ISR、HW/LEO、`acks`、`min.insync.replicas`、Consumer Group、KRaft Controller |
| 02 | [业务数据库与 Kafka 一致性](02_业务数据库与Kafka一致性.md) | 双写故障窗口、Kafka 事务边界、Transactional Outbox、本地消息表、消费端 Inbox 幂等、CDC/2PC/Saga/对账选型与核心方案总结 |
| 03 | [关键概念对比](03_关键概念对比.md) | 9 组高频易混概念判定标准（Partition vs Replica、Replica vs ISR、Leader vs Controller、Producer 幂等 vs 业务幂等 等） |
| 04 | [故障链路分析](04_故障链路分析.md) | 三条典型故障链路拆解：Producer 超时、Partition Leader 宕机、业务成功但 Offset 未提交 |
| 05 | [核心问答与专题总结](05_核心问答与专题总结.md) | 10 道 Kafka 与分布式可靠性核心知识问答 + 写入可靠性与消费一致性两条主线总结 |
| 06 | [可靠性系统设计案例](06_可靠性系统设计案例.md) | 实时位置事件热点计算可靠性设计、实验验证边界与进阶思考题 |

## 二、本地三节点实验手册

实验目录使用 Apache Kafka 4.0.2 KRaft 三节点本地集群（[docker-compose.kafka.yml](实验手册/docker-compose.kafka.yml)），用于按需验证核心机制：

| 序号 | 实验文档 | 验证目标 |
|---:|---|---|
| 01 | [实验环境与基线](实验手册/01_实验环境与基线.md) | 启动三节点 KRaft 集群、建 Topic、查看 Leader/Replicas/ISR 基线 |
| 02 | [分区、副本与写入确认实验](实验手册/02_分区副本与写入确认实验.md) | 停止 Follower 观察 ISR 收缩，验证 `acks=all` 与 `min.insync.replicas` 的写入拒绝行为 |
| 03 | [Leader 故障切换实验](实验手册/03_Leader故障切换实验.md) | 停止 Partition Leader 观察重新选主，区分数据面 Leader 与 KRaft Controller |
| 04 | [Offset 重放与重复消费实验](实验手册/04_Offset重放与重复消费实验.md) | 查看 Consumer Group Offset、执行重置与重放，验证 At-least-once 与重复消费 |
| 05 | [重试、幂等与事务边界实验](实验手册/05_重试幂等与事务边界实验.md) | 验证 Producer 幂等、Kafka 事务与业务幂等/外部数据库之间的真实边界 |

## 官方参考

- [Kafka 4.0 Design](https://kafka.apache.org/40/design/design/)
- [Kafka 4.0 KRaft](https://kafka.apache.org/40/operations/kraft/)
- [Kafka 4.0 Basic Operations](https://kafka.apache.org/40/operations/basic-kafka-operations/)
- [Kafka 4.0 Configuration](https://kafka.apache.org/40/configuration/)
