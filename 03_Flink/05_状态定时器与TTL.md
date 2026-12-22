# 05 状态、定时器与 TTL

## 状态保存什么

状态是跨记录保留的计算信息。窗口聚合即使没有在代码里显式声明 Map，也通常存在窗口状态。普通成员变量或静态 HashMap 不会自动获得 Flink 管理状态的恢复能力。

| 状态 | 含义 | 例子 |
|---|---|---|
| Keyed State | 按当前业务 key 隔离的状态 | 每个区域的计数、每辆车最后一次位置 |
| Operator State | 与算子并行实例相关，可按规则重分配 | 某些源或算子的实例级进度 |
| ValueState | 一个值 | 当前 key 的最后事件时间 |
| MapState | 一组映射 | 当前 key 下的 event_id → 已见标记 |
| ListState | 一组值 | 需要保留的一组事件 |

使用 Keyed State 先建立 keyed stream；处理当前记录时访问的是当前 key 对应的状态，不是所有 key 的全局共享表。[状态 API 与 TTL](https://nightlies.apache.org/flink/flink-docs-release-2.2/docs/dev/datastream/fault-tolerance/state/)

## 去重 key 怎么选

如果按 region_id 分组后用 MapState 记 event_id，只能在当前区域范围内去重。相同 event_id 被错误写成不同区域时，不能因此保证全局去重。

若业务要求全局按 event_id 去重，应先按 event_id 建立去重状态，再按 region_id 重新分组做窗口统计，并定义同一 ID 内容冲突时保留哪条。记住完整历史 ID 会无限增长，必须确定事件身份、去重范围、状态期限和重放政策。

## Timer 与 TTL 不一样

Timer 是预约回调。在 KeyedProcessFunction 中，事件时间定时器随 Watermark 达到目标时间触发，处理时间定时器随机器时钟达到目标时间触发。事件时间不推进时，事件时间 Timer 不会因真实时间流逝自行触发。[官方 Process Function 与 Timer](https://nightlies.apache.org/flink/flink-docs-release-2.2/docs/dev/datastream/operators/process_function/)

TTL 是状态过期政策。所选 2.2 版本的这一状态 API 支持处理时间 TTL；它不等于事件时间窗口的 allowed lateness。过期是否可读、什么时候物理清理与配置及 backend 有关，不应理解为准点删除所有状态。

例子：去重 TTL 为 24 小时，同一 e1 第一次到来后记为已见。保留期内再次到来可以过滤；过期后重放可能再次计数。TTL 是有限记忆范围，不能证明永久业务幂等。若必须按事件时间清理，需结合事件时间 Timer 和明确的迟到/重放边界设计。

## State Backend 与 Checkpoint Storage

State Backend 决定运行时状态怎样组织和访问；Checkpoint Storage 决定快照怎样持久保存。HashMapStateBackend 在 JVM 堆中维护对象；EmbeddedRocksDBStateBackend 在本地 RocksDB 中维护序列化状态。RocksDB 本地目录不等于可在机器故障后使用的远端快照存储。[官方 State Backend](https://nightlies.apache.org/flink/flink-docs-release-2.2/docs/ops/state/state_backends/)、[Checkpoint Storage](https://nightlies.apache.org/flink/flink-docs-release-2.2/docs/dev/datastream/fault-tolerance/checkpointing/)

入门先理解职责，不提前进行 backend 参数调优。状态大小由 key 数量、每个 key 的信息量和保留期限共同影响。

## 自测与参考答案

1. 按区域去重是否一定全局唯一？——不是，要看相同 ID 是否可能进入不同区域及状态范围。
2. TTL 24 小时，是否永远不会重复计数？——不是，超出保留范围的重放可能再次进入计算。
3. Timer 到期为何没执行？——先检查它是事件时间还是处理时间；事件时间 Timer 取决于 Watermark。

下一篇：[Checkpoint、恢复与一致性](06_Checkpoint恢复与一致性.md)。
