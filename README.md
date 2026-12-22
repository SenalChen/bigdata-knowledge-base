# BigData Knowledge Base

> 面向数据平台与大数据工程方向的结构化技术知识库，聚焦 **分布式系统基础、Apache Kafka、Apache Flink 与复杂分析 SQL** 四大核心模块，配套本地可复现的 Kafka 三节点故障实验手册与 SQL 沙盒测试库。

---

## 项目特点

- **聚焦底层机理与边界**：围绕“正常路径 → 故障窗口 → 恢复机制 → 取舍边界”组织知识点，重点厘清工程实践中最容易混淆的概念边界。
- **理论与本地实验互证**：除概念词典与故障链路分析外，提供基于 Apache Kafka 4.0.2 KRaft 的三节点本地 Docker 实验环境，可直接验证 ISR 收缩、写入拒绝、Leader 切换与 Offset 重放。
- **SQL 思维体系化沉淀**：从集合执行顺序、粒度防膨胀、CTE 分步拆解到窗口函数、断岛模型、留存漏斗及 Spark/Flink SQL 迁移，配有统一沙盒测试库，可直接在 DuckDB / PostgreSQL / SQLite 中运行验证。
- **双工具友好**：全部文档采用标准 Markdown 与相对路径链接，既适合在 GitHub 直接在线阅读，也可作为 Obsidian 本地知识库检索。

---

## 核心知识脉络

```mermaid
flowchart LR
    A["01 分布式系统：部分失败 / 分区复制 / CAP / 恢复语义"] --> B["02 Apache Kafka：Partition / ISR / ACK / Outbox-Inbox / 故障实验"]
    B --> C["03 Apache Flink：Event Time / Watermark / 窗口 / 状态 / Checkpoint / 反压"]
    A --> D["04 分析型 SQL：执行顺序 / 防膨胀 / CTE / 窗口函数 / 断岛留存 / 调优"]
    D --> C
```

---

## 目录结构

| 模块 | 覆盖内容 | 文档数 | 入口 |
|---|---|---:|---|
| **[01_分布式系统](01_分布式系统/README.md)** | 部分失败与超时不确定性、Partition 与 Replication、一致性与 CAP 取舍、WAL/Checkpoint/Offset/重试/幂等词典、核心概念速查表与自测 | 7 | [进入专题](01_分布式系统/README.md) |
| **[02_Kafka](02_Kafka/README.md)** | Kafka 核心机制词典、业务数据库与 Kafka 一致性（Outbox/本地消息表/Inbox/事务边界）、易混概念对比、典型故障链路分析、核心问答、可靠性系统设计案例及三节点实验手册 | 13 | [进入专题](02_Kafka/README.md) |
| **[03_Flink](03_Flink/README.md)** | 流计算定位、运行架构与并行度、事件时间与 Watermark、窗口触发与迟到处理、状态/定时器/TTL、Checkpoint 恢复与一致性、SQL 接入与反压、概念关系图与自测 | 9 | [进入专题](03_Flink/README.md) |
| **[04_SQL](04_SQL/README.md)** | 逻辑执行顺序与条件聚合、多表连接防膨胀、CTE 流水线拆解、数据透视与维表补零、自连接与去重、窗口函数与 TopN、偏移与滑动窗口、断岛问题、留存漏斗口径、性能调优与 Spark/Flink SQL 迁移 | 12 | [进入专题](04_SQL/README.md) |

完整目录导航亦可查看 [00_知识库总览.md](00_知识库总览.md)。

---

## 高频专题直达

- **核心词典与速查**：[核心概念速查表](01_分布式系统/05_核心概念速查表.md) · [存储恢复与消息语义词典](01_分布式系统/04_存储恢复与消息语义词典.md) · [Kafka 核心机制词典](02_Kafka/01_Kafka核心机制词典.md)
- **一致性与故障排查**：[业务数据库与 Kafka 一致性](02_Kafka/02_业务数据库与Kafka一致性.md) · [Kafka 关键概念对比](02_Kafka/03_关键概念对比.md) · [Kafka 故障链路分析](02_Kafka/04_故障链路分析.md)
- **Flink 流计算核心**：[事件时间与 Watermark](03_Flink/03_事件时间与Watermark.md) · [窗口与迟到处理](03_Flink/04_窗口与迟到处理.md) · [Checkpoint 恢复与一致性](03_Flink/06_Checkpoint恢复与一致性.md)
- **复杂 SQL 与大数据迁移**：[窗口函数与分组 TopN](04_SQL/06_窗口函数与分组TopN.md) · [连续行为与断岛问题](04_SQL/08_连续行为与断岛问题.md) · [留存漏斗与复杂口径](04_SQL/09_留存漏斗与复杂口径.md) · [性能调优与大数据迁移](04_SQL/10_性能调优与大数据迁移.md)
- **系统设计与自测**：[Kafka 核心问答与专题总结](02_Kafka/05_核心问答与专题总结.md) · [Kafka 可靠性系统设计案例](02_Kafka/06_可靠性系统设计案例.md) · [Flink 概念关系图与自测](03_Flink/08_概念关系图与自测.md)

---

## 本地实验快速开始

### 1. Kafka 三节点 KRaft 本地故障实验

基于 Apache Kafka 4.0.2（KRaft 模式，无需 ZooKeeper），需本地已安装 Docker：

```bash
cd 02_Kafka/实验手册
docker compose -f docker-compose.kafka.yml up -d
```

详细基线检查、ISR 收缩、`acks=all` 拒写、Leader 故障切换与 Offset 重放步骤见 [01_实验环境与基线.md](02_Kafka/实验手册/01_实验环境与基线.md)。

### 2. SQL 沙盒练习环境

[04_SQL/00_练习环境与测试数据.sql](04_SQL/00_练习环境与测试数据.sql) 提供 5 张精简业务表（`users`、`orders`、`order_items`、`user_login_logs`、`vehicle_events`），兼容 **DuckDB / PostgreSQL / SQLite 3.25+ / Spark SQL**，导入后可直接运行第 01～10 节全部案例与练习题。

---

## 四组最易混淆的核心边界

```text
数据库 WAL          ≠  Kafka Partition Log
Flink Checkpoint   ≠  Kafka Consumer Offset
Kafka Producer 幂等 ≠  业务幂等
Kafka 事务          ≠  业务数据库与 Kafka 的自动分布式事务
```
