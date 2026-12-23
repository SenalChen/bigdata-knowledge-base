# 03 CTE（WITH）分步拆解思维——把复杂 SQL 写成流水线

> 模块二：拆解思维与数据变形  
> 练习数据：[00_练习环境与测试数据.sql](00_练习环境与测试数据.sql)

---

## 零、前置知识热身

1. **为什么下面的 SQL 会把“只下过取消单、没下过支付单”的用户漏掉？应该怎么改？**
   ```sql
   SELECT u.user_id, o.order_id
   FROM users u
   LEFT JOIN orders o ON u.user_id = o.user_id
   WHERE o.status = 'paid';
   ```
2. **手写小测**：从 `users` 和 `user_login_logs` 中找出**从未登录过**的用户（用 `NOT EXISTS` 写）。

---

## 一、先导案例：写不出复杂 SQL，90% 是因为没学会“分步拆表”

### 业务需求
找出**“高价值活跃用户”**：条件是该用户必须同时满足：
1. 有效消费总额（`paid`）**高于全平台所有用户的平均有效消费额**（注意：没付过款的用户也要算进分母吗？业务明确要求“按有支付记录的用户均值计算”）；
2. 且该用户累计**登录天数 ≥ 3 天**（注意：同一天登录多次只算 1 天！）。

最后输出：`user_id, user_name, city, paid_amt, login_days, platform_avg_amt`。

### 1. 为什么直接硬写会崩？
因为这里混杂了 **3 种完全不同的粒度**：
- 订单表 `orders`：粒度是“订单”
- 登录表 `user_login_logs`：粒度是“每次登录事件（一天可能多条）”
- 平台平均值：粒度是“全平台 1 行标量”

如果用嵌套子查询硬写，括号套括号，写到一半连自己都不知道当前在哪一层。

### 2. 用“流水线思维（CTE）”拆成 4 张干干净净的中间表

- **Step 1（`user_spend`）**：把 `orders` 过滤 `paid` 后按 `user_id` 聚合，算出每人总消费。→ **粒度：1 用户 1 行**
- **Step 2（`platform_avg`）**：直接基于 Step 1 的 `user_spend`，算出平台人均消费 `AVG(paid_amt)`。→ **粒度：全平台 1 行**
- **Step 3（`user_login_days`）**：把 `user_login_logs` 按 `user_id` 算 `COUNT(DISTINCT login_date)`。→ **粒度：1 用户 1 行**
- **Step 4（主查询）**：把 `users`、`user_spend`、`user_login_days` 按 `user_id` 连起来，再 `CROSS JOIN` 那 1 行的 `platform_avg`，最后加 `WHERE` 筛选！

### 3. 手工推演验证（先口算，再跑代码）

- `user_spend`：用户1=200，用户2=450，用户3=300，用户4=600，用户6=60 → 平台均值 = `(200+450+300+600+60)/5 = 322.00`
- 高于 `322.00` 的用户：用户2（450）、用户4（600）
- `user_login_days`：
  - 用户2 登录日期：`10-01, 10-02, 10-04` → `3 天`（达标！）
  - 用户4 登录日期：`10-03, 10-04, 10-05, 10-06` → `4 天`（达标！）
- 最终输出：用户2（李四）和用户4（赵六）。

### 4. 映射成 SQL

```sql
WITH user_spend AS (
    SELECT user_id, SUM(amount) AS paid_amt
    FROM orders
    WHERE status = 'paid'
    GROUP BY user_id
),
platform_avg AS (
    SELECT AVG(paid_amt) AS avg_amt
    FROM user_spend
),
user_login_days AS (
    SELECT user_id, COUNT(DISTINCT login_date) AS login_days
    FROM user_login_logs
    GROUP BY user_id
)
SELECT
    u.user_id,
    u.user_name,
    u.city,
    us.paid_amt,
    ul.login_days,
    ROUND(pa.avg_amt, 2) AS platform_avg_amt
FROM users u
JOIN user_spend us ON u.user_id = us.user_id
JOIN user_login_days ul ON u.user_id = ul.user_id
CROSS JOIN platform_avg pa
WHERE us.paid_amt > pa.avg_amt
  AND ul.login_days >= 3
ORDER BY us.paid_amt DESC;
```

---

## 二、核心知识点梳理

### 1. 什么是 CTE（Common Table Expression，`WITH` 语法）？

你可以把 CTE 想象成**在一条 SQL 内部定义的“临时视图/中间变量”**：
- 语法结构：
  ```sql
  WITH cte_1 AS (
      SELECT ...
  ),
  cte_2 AS (
      SELECT ... FROM cte_1 ... -- 后面的 CTE 可以直接引用前面的 CTE！
  )
  SELECT ... FROM cte_2 ...;
  ```
- **注意逗号**：多个 CTE 之间用逗号 `,` 分隔，**最后一个 CTE 后面没有逗号**，紧跟主查询 `SELECT`。

### 2. 为什么 30 年工程师强烈建议“能用 CTE 就不用多层嵌套子查询”？

1. **自上而下阅读，符合人类思维**：先定义步 1，再定义步 2，最后组装，像写 Python/Java 函数一样清晰。
2. **天然防扇出**：每个 CTE 强制你思考“这张中间表的主键/粒度是什么”，不会混在一起算。
3. **可复用**：就像案例中的 `user_spend`，既被 `platform_avg` 引用，又被最终 `SELECT` 引用，不需要把同一段聚合逻辑复制粘贴两遍。
4. **极易调试**：哪一步出数不对，把最后的 `SELECT * FROM cte_2;` 单独高亮跑一下，10 秒定位问题（就像打断点看变量）。

### 3. 大数据工程里的 CTE 习惯（Spark SQL / Flink SQL / Hive 通用）

- 给每个 CTE 起**能表达粒度**的名字：`user_daily_orders`（用户×天）、`region_1m_heat`（区域×分钟），一看名字就知道一行代表什么。
- 每个 CTE **只做一件事**：要么只做清洗/过滤，要么只做一次聚合，要么只做一次关联。**不要在一个 CTE 里既做 3 表 JOIN 又做多层条件聚合**。

### 4. 子查询 vs CTE 对比、递归 CTE 与性能误区

**（1）嵌套子查询 vs CTE 直观对比（绕开 `WHERE` 不能用窗口函数的限制）：**

```sql
-- 嵌套子查询：从里往外读，嵌套多层后难以维护
SELECT user_id, order_id
FROM (
    SELECT
        user_id,
        order_id,
        ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY order_time DESC) AS rn
    FROM orders
) t
WHERE rn = 1;

-- CTE：从上往下读，结构清晰
WITH ranked_orders AS (
    SELECT
        user_id,
        order_id,
        ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY order_time DESC) AS rn
    FROM orders
)
SELECT user_id, order_id
FROM ranked_orders
WHERE rn = 1;
```

**（2）递归 CTE（`WITH RECURSIVE`）**：除了常规分层拆解，CTE 还支持自引用递归，常用于**树形/组织架构遍历**，或**动态生成连续日期序列**（补齐没有交易的断档日）。

**（3）常见性能误区：CTE 会自动缓存/变快吗？**
- **不一定。** 写 CTE 并不等于数据库一定会把它物化成临时表。
- 在 **MySQL 8.0 / PostgreSQL 12+ / Spark SQL** 中，对只引用一次的简单 CTE，优化器通常会将其**内联展开**回主查询，以便继续把外层 `WHERE` 条件下推到原表走索引或分区裁剪。
- **版本注意**：MySQL 5.7 不支持 CTE，**MySQL 8.0** 起才支持；PostgreSQL / Spark SQL / Hive / DuckDB / SQLite 3.8.3+ 均支持。

---

## 三、相关实战练习

请全部使用 **`WITH`（CTE）分步拆解** 的方式完成以下 3 题：

1. **【CTE 基础：多步过滤与城市平均对比】**  
   基于 `orders` 和 `users`，先算出**每个用户的有效消费金额**（无消费记为 0），再算出**该用户所在城市的人均消费**，最后列出所有用户及其“个人消费 - 城市均值”的差额（只筛选出高于自己所在城市均值的用户）。
2. **【CTE 复用：品类贡献度（占比）】**  
   基于 `orders` 和 `order_items`，仅统计 `status = 'paid'` 的订单，计算每个商品类目（`category`）的**销售额（`qty * unit_price`）**以及该类目占**全平台总销售额的百分比**（保留 2 位小数），按占比降序排列。
3. **【时空场景：车辆超速与多区域活跃筛选】**  
   基于 `vehicle_events`（先过滤掉 `region_id IS NULL` 的脏数据）：
   - 统计每辆车出现在多少个**不同区域**（`region_cnt`），以及平均速度（`avg_speed`）；
   - 找出**跨区域（`region_cnt >= 2`）且平均速度高于所有合法事件全局平均速度**的车辆，输出 `vehicle_id, region_cnt, avg_speed, global_avg_speed`。

---

## 四、参考答案与错因解析

> [!tip]- 点击展开本节参考答案与前置热身答案
>
> ### 「零、前置知识热身」答案
> 1. `WHERE o.status = 'paid'` 在 `LEFT JOIN` 之后执行，会把右表为 `NULL` 的行过滤掉，导致 `LEFT JOIN` 退化成 `INNER JOIN`。应把条件移到 `ON u.user_id = o.user_id AND o.status = 'paid'`。
> 2. 参考 SQL：
>
> ```sql
> SELECT u.user_id, u.user_name
> FROM users u
> WHERE NOT EXISTS (
>     SELECT 1 FROM user_login_logs l WHERE l.user_id = u.user_id
> );
> ```
>
> ### 题 1 参考答案
> ```sql
> WITH user_amt AS (
>     SELECT
>         u.user_id,
>         u.user_name,
>         u.city,
>         COALESCE(SUM(o.amount), 0) AS paid_amt
>     FROM users u
>     LEFT JOIN orders o ON u.user_id = o.user_id AND o.status = 'paid'
>     GROUP BY u.user_id, u.user_name, u.city
> ),
> city_avg AS (
>     SELECT city, AVG(paid_amt) AS avg_city_amt
>     FROM user_amt
>     GROUP BY city
> )
> SELECT
>     ua.user_id,
>     ua.user_name,
>     ua.city,
>     ua.paid_amt,
>     ROUND(ca.avg_city_amt, 2) AS avg_city_amt,
>     ROUND(ua.paid_amt - ca.avg_city_amt, 2) AS diff_amt
> FROM user_amt ua
> JOIN city_avg ca ON ua.city = ca.city
> WHERE ua.paid_amt > ca.avg_city_amt
> ORDER BY diff_amt DESC;
> ```
>
> ### 题 2 参考答案
> ```sql
> WITH cat_sales AS (
>     SELECT
>         oi.category,
>         SUM(oi.qty * oi.unit_price) AS cat_amt
>     FROM order_items oi
>     JOIN orders o ON oi.order_id = o.order_id
>     WHERE o.status = 'paid'
>     GROUP BY oi.category
> ),
> total_sales AS (
>     SELECT SUM(cat_amt) AS all_amt FROM cat_sales
> )
> SELECT
>     c.category,
>     c.cat_amt,
>     ROUND(c.cat_amt * 100.0 / t.all_amt, 2) AS pct
> FROM cat_sales c
> CROSS JOIN total_sales t
> ORDER BY pct DESC;
> ```
> *(掌握第 06 节窗口函数后，第 2 题甚至不需要 `total_sales` 这个 CTE，用 `SUM(cat_amt) OVER()` 一行即可完成；此处先练熟 CTE 拆解思维。)*
>
> ### 题 3 参考答案
> ```sql
> WITH clean_events AS (
>     SELECT event_id, vehicle_id, region_id, speed
>     FROM vehicle_events
>     WHERE region_id IS NOT NULL
> ),
> global_stat AS (
>     SELECT AVG(speed * 1.0) AS global_avg_speed
>     FROM clean_events
> ),
> vehicle_stat AS (
>     SELECT
>         vehicle_id,
>         COUNT(DISTINCT region_id) AS region_cnt,
>         AVG(speed * 1.0) AS avg_speed
>     FROM clean_events
>     GROUP BY vehicle_id
> )
> SELECT
>     v.vehicle_id,
>     v.region_cnt,
>     ROUND(v.avg_speed, 2) AS avg_speed,
>     ROUND(g.global_avg_speed, 2) AS global_avg_speed
> FROM vehicle_stat v
> CROSS JOIN global_stat g
> WHERE v.region_cnt >= 2
>   AND v.avg_speed > g.global_avg_speed;
> ```
