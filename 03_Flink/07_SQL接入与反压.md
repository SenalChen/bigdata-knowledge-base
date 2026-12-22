# 07 SQL、接入与反压

## 先认识基本变换

| 操作 | 含义 | 示例 |
|---|---|---|
| map | 一条输入变成一条输出 | 把合法经纬度映射为业务字段 |
| filter | 根据条件保留记录 | 过滤空 region_id |
| flatMap | 一条输入产生零条或多条输出 | 拆开一批事件并跳过非法项 |
| keyBy | 按业务 key 重分配数据 | 按区域维护窗口状态 |
| 聚合 | 合并多条记录的信息 | count、sum 或自定义累加器 |

这里只学习职责，实战再核实方法和类型契约。[官方算子说明](https://nightlies.apache.org/flink/flink-docs-release-2.2/docs/dev/datastream/operators/overview/)

## 流式 SQL 为什么会有更新

动态表是随输入变化的关系视图。持续查询不断维护结果，而不是在启动时一次性读取全部无界输入。

例子：A 区域收到三条事件，非窗口 GROUP BY 的结果可能依次成为 A=1、A=2、A=3。输出变更流用于表达这些变化，不意味着表里最终存在三行 A。Changelog 可包含插入、更新前、更新后或删除信息；具体模式由查询与 Sink 能力共同决定。[动态表与持续查询](https://nightlies.apache.org/flink/flink-docs-release-2.2/docs/dev/table/concepts/dynamic_tables/)

Append Sink 只能接收追加结果；Upsert Sink 按键维护当前值。并非每个聚合都能写入任意 Sink。窗口聚合也不能一概认定只追加一次，需看查询、触发和更新政策。

SQL 事件时间需要明确时间字段及 Watermark。Java 窗口的 allowed lateness 方法不直接对应任意 SQL 迟到配置；选用 SQL 查询后按其版本文档核实支持范围。

## Kafka 接入先确认哪些事

| 设置或概念 | 为什么需要 |
|---|---|
| Topic、Broker 地址 | 确认数据源和网络可达性 |
| 反序列化与 Schema | 把字节解析为有明确字段类型的事件 |
| Starting Offsets | 无快照的新作业从哪里开始读 |
| Checkpoint 中的 Source 状态 | 已恢复作业从与快照匹配的位置继续 |
| Event Time / Watermark | 让窗口使用正确的业务时间 |
| Connector 依赖 | 接入实现独立于核心计算库，按版本核实 |

没有快照的新启动与从快照恢复要分开理解。Kafka 上提交的消费进度可以用于观察，但不应替代快照中保存的恢复位置。[官方 Kafka Source](https://nightlies.apache.org/flink/flink-docs-release-2.2/docs/connectors/datastream/kafka/)

## 反压怎样传播

```text
事件流向：Source → 清洗 → 窗口聚合 → 慢 Sink
压力传播：Source ← 清洗 ← 窗口聚合 ← 慢 Sink
```

下游消费慢于上游生产，输出缓冲资源受限，压力便向上游传播。Source 的反压很高可能由下游引起，不能直接断定输入读取端本身最慢。[反压与任务指标](https://nightlies.apache.org/flink/flink-docs-release-2.2/docs/ops/monitoring/back_pressure/)

看每个 subtask 的 busy、idle、backpressured 时间，并结合吞吐、Lag、外部系统耗时和资源判断：

- 多个上游实例反压、Sink 写入耗时上升：慢 Sink 是候选瓶颈。
- 一个聚合实例很忙，其余很闲：可能有热 key，也可能存在实例资源差异。
- 很多实例空闲：可能缺少输入、输入分配不均或某些依赖等待。

这些只是诊断假设，需实验和指标验证。Kafka Lag 增长意味着积压，不单独证明数据丢失；Watermark 停滞也不等于一定存在反压。

## 自测与参考答案

1. SQL 输出 A=1、A=2、A=3，应该累计成 6 吗？——不应默认累加，它们可能是同一 key 的完整结果更新。
2. 新作业从 latest 启动会读取所有历史数据吗？——不会；起点策略和恢复路径必须明确。
3. Source 被反压是不是应该首先增加 Source 并行度？——先沿下游寻找瓶颈，增加输入能力可能加重积压。

下一篇：[概念关系图与自测](08_概念关系图与自测.md)。
