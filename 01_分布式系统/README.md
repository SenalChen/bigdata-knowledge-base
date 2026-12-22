# 01 分布式系统

> 返回总览：[00_知识库总览.md](../00_知识库总览.md)

本专题整理数据基础设施通用的分布式理论基础：部分失败、数据分区与复制、一致性模型与 CAP 取舍，以及存储恢复与消息处理语义的底层边界。

## 目录索引

| 序号 | 文档 | 核心知识点 |
|---:|---|---|
| 01 | [分布式系统为什么复杂](01_分布式系统为什么复杂.md) | 部分失败、超时只代表结果未知、网络不确定性、故障检测误判与重试风险 |
| 02 | [Partition 与 Replication](02_Partition与Replication.md) | 横向扩展与容错分工、分区键与局部顺序、热点倾斜、Replication Factor 与 ISR |
| 03 | [Consistency 与 CAP](03_Consistency与CAP.md) | ACID 一致性 / 副本一致性 / 线性一致性 / 最终一致性区分、网络分区下的 CAP 取舍 |
| 04 | [存储恢复与消息语义词典](04_存储恢复与消息语义词典.md) | WAL、Checkpoint、Offset、重试、幂等、事务、At-most/At-least/Exactly-once、Outbox/Inbox |
| 05 | [核心概念速查表](05_核心概念速查表.md) | 分布式与 Kafka 高频关键词一页式定义、常见混淆与四组核心“不等于”边界 |
| 06 | [概念关系图与自测](06_概念关系图与自测.md) | 端到端数据链路因果图与 12 道核心概念自测题 |

## 相关专题延伸

- 映射到具体消息系统机制：[02_Kafka/README.md](../02_Kafka/README.md)
- 流式状态恢复与一致性边界：[Checkpoint 恢复与一致性](../03_Flink/06_Checkpoint恢复与一致性.md)

## 官方与经典参考

- [CAP 论文（Gilbert & Lynch）](https://www.cs.princeton.edu/courses/archive/spr22/cos418/papers/cap.pdf)
