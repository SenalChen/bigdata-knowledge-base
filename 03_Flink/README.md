# 03 Flink

> 返回总览：[00_知识库总览.md](../00_知识库总览.md) · 关联速查：[核心概念速查表](../01_分布式系统/05_核心概念速查表.md)

本专题整理 Apache Flink（参考版本 2.2）的核心概念体系，围绕流式计算链路“定位 → 运行架构 → 事件时间 → 窗口 → 状态 → 容错恢复 → SQL 与反压”展开，结合车辆位置事件与区域热度统计场景进行机理拆解。

## 目录索引

| 序号 | 文档 | 核心知识点 |
|---:|---|---|
| 01 | [Flink 定位与数据流](01_Flink定位与数据流.md) | 无界流持续计算定位、Source/Transformation/Sink 链路、DataStream 与 Flink SQL 选型 |
| 02 | [运行架构与并行度](02_运行架构与并行度.md) | JobManager/TaskManager/Task Slot/Subtask 职责、并行度、算子链、`keyBy` 路由与倾斜 |
| 03 | [事件时间与 Watermark](03_事件时间与Watermark.md) | Event Time / Processing Time / Ingestion Time 区别、乱序与 Watermark 推进逻辑、空闲分区阻塞 |
| 04 | [窗口与迟到处理](04_窗口与迟到处理.md) | 滚动/滑动/会话窗口边界、Trigger 触发、`allowed lateness` 状态保留与更新输出、超时侧输出 |
| 05 | [状态、定时器与 TTL](05_状态定时器与TTL.md) | Keyed State 与 Operator State、ValueState/MapState、事件时间/处理时间 Timer、State TTL 清理边界 |
| 06 | [Checkpoint、恢复与一致性](06_Checkpoint恢复与一致性.md) | 分布式快照与输入位点对齐、Barrier 机制、Checkpoint vs Savepoint、端到端 Exactly-once 与外部副作用边界 |
| 07 | [SQL、Kafka 与反压](07_SQL接入与反压.md) | 动态表与 Changelog（Append/Retract/Upsert）、Kafka Source/Sink 衔接、反压传播机理与定位思路 |
| 08 | [概念关系图与自测](08_概念关系图与自测.md) | 核心机制 Mermaid 关系图、窗口迟到演练题与 8 道高频核心自测题 |

## 相关专题延伸

- 批 SQL 向流式 Flink SQL 迁移对比：[SQL 性能调优与大数据迁移](../04_SQL/10_性能调优与大数据迁移.md)
- 上游消息可靠性与 Offset 语义：[02_Kafka/README.md](../02_Kafka/README.md)

## 官方参考

- [Apache Flink 2.2 Learn Flink](https://nightlies.apache.org/flink/flink-docs-release-2.2/docs/learn-flink/overview/)
