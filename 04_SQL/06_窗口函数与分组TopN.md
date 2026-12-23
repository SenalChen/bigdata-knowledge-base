# 06 窗口函数核心原理与分组 TopN

> 模块三：窗口函数与高频算法  
> 练习数据：[00_练习环境与测试数据.sql](00_练习环境与测试数据.sql)

---

## 零、前置知识热身

1. **不用窗口函数，如何在一张表里实现“找出同城市两两配对且不重复、不自连的用户组合”？** 核心连接条件怎么写？
2. **手写小测**：从 `orders` 表中（仅限 `status = 'paid'`），用 `NOT EXISTS` 找出**每个用户金额最大的一笔订单**（金额相同时取 `order_id` 较大的那笔）。

---

## 一、先导案例：告别繁琐回表，`GROUP BY` 和窗口函数的本质区别

### 业务需求
在 `orders` 表（仅看 `status = 'paid'`）中，老板同时想看：
1. 每笔订单的明细（`order_id, user_id, amount`）
2. **这个用户一共花了多少钱**（`user_total_amt`）
3. **这笔订单在该用户所有订单里金额排第几**（`amt_rank`）

并且只保留**每个用户金额排前 2 名**的订单！

### 1. 先看迷你输入表（`orders` 中用户 1 和用户 2 的 `paid` 订单）

| order_id | user_id | amount |
|---:|---:|---:|
| 101 | 1 | 120.00 |
| 102 | 1 | 80.00 |
| 104 | 2 | 300.00 |
| 106 | 2 | 150.00 |

### 2. 手工推演（理解“不折叠行数”的神奇画框）

- 以前学 `GROUP BY user_id` 时，数据会被**折叠**成 2 行（用户 1 一行、用户 2 一行），原本每笔订单的 `order_id` 丢了。
- **窗口函数（Window Function）** 的核心思想是：**行数一行不减**！只是在每行旁边**临时画一个框（Window）**，把同一 `user_id` 的行框在一起算一个总和或排个名，然后把结果直接贴回到原本的每一行后面！

| order_id | user_id | amount | 框内总和 `user_total_amt` | 框内金额排名 `rn` |
|---:|---:|---:|---:|---:|
| 101 | 1 | 120.00 | 200.00 | 1 |
| 102 | 1 | 80.00 | 200.00 | 2 |
| 104 | 2 | 300.00 | 450.00 | 1 |
| 106 | 2 | 150.00 | 450.00 | 2 |

- **关键一步**：能不能在同一个 `SELECT` 里写 `WHERE rn <= 2`？  
  **不能！** 回想第 01 节的执行顺序：`WHERE` 在 `WINDOW` 之前执行！所以必须用 **CTE（或子查询）** 把窗口排名先算出来，再在外层 `WHERE rn <= 2` 过滤！（注：DuckDB/Snowflake 支持 `QUALIFY rn <= 2`，但标准 SQL/PG/Spark/MySQL 都建议用 CTE + 外层 `WHERE`，100% 通用）。

### 3. 映射成 SQL

```sql
WITH ranked_orders AS (
    SELECT
        order_id,
        user_id,
        amount,
        SUM(amount) OVER (PARTITION BY user_id) AS user_total_amt,
        ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY amount DESC, order_id DESC) AS rn
    FROM orders
    WHERE status = 'paid'
)
SELECT order_id, user_id, amount, user_total_amt, rn
FROM ranked_orders
WHERE rn <= 2
ORDER BY user_id, rn;
```

---

## 二、核心知识点梳理

### 1. 窗口函数语法三要素

```sql
函数名(...) OVER (
    [PARTITION BY 分组列]   -- 决定“把哪些行划进同一个框”，不写则全表为一个大框
    [ORDER BY 排序列]      -- 决定框内按什么顺序排队（排名函数必写，聚合函数写了会变成累计！）
    [ROWS/RANGE 窗口范围]  -- 见第 07 节
)
```

- **超实用技巧**：`SUM(amount) OVER()`（括号里什么都不写）= 全表总金额！对比第 03 节算品类占比时专门多写的一个 `total_sales` CTE，这里一行 `cat_amt * 100.0 / SUM(cat_amt) OVER()` 即可直接完成。

### 2. 三大排名函数区别（高频核心，以分数 `100, 100, 90` 为例）

| 函数 | 排序结果（100, 100, 90） | 特点与适用场景 |
|---|---|---|
| **`ROW_NUMBER()`** | `1, 2, 3` | **绝不并列**，强行按顺序给唯一序号。**最适合去重（`rn = 1`）和固定分页/固定取 N 条** |
| **`RANK()`** | `1, 1, 3` | **并列跳号**（两个第 1 名，没有第 2 名，直接第 3 名）。适合“奥林匹克式名次” |
| **`DENSE_RANK()`** | `1, 1, 2` | **并列不跳号**（两个第 1 名，紧接着第 2 名）。**最适合“取前三名金额档位（含并列）”** |

> **30 年经验提醒**：用 `ROW_NUMBER()` 做去重或 Top1 时，**`ORDER BY` 末尾尽量加一个唯一列（如 `order_id DESC`）**，否则当排序字段相同时，每次执行返回哪一行是不确定的！

### 3. 窗口函数在执行顺序里的精准位置

```text
FROM/JOIN → WHERE → GROUP BY → HAVING → SELECT(含普通表达式) → WINDOW 函数 → DISTINCT → ORDER BY → LIMIT
```
这意味着：
1. `WHERE` 过滤掉的行，**不会进入**窗口框里（所以可以先 `WHERE status = 'paid'` 再排名）。
2. 如果同时写了 `GROUP BY` 和窗口函数，**窗口函数是在 `GROUP BY` 聚合之后才算的**！例如可以先按 `(city, user_id)` `GROUP BY` 算出每人总额，再在同一层用 `RANK() OVER(PARTITION BY city ORDER BY SUM(amount) DESC)` 对每个人排名！

---

## 三、相关实战练习

1. **【窗口替代自连接：重写“每个用户最新订单”】**  
   用 `ROW_NUMBER()` 重写第 05 节先导案例：查出 `orders` 表中（`status = 'paid'`）每个用户的**最后一笔订单**（按 `order_time DESC, order_id DESC` 排序取第 1 条），对比一下代码是不是比 `NOT EXISTS` 简洁十倍？
2. **【聚合 + 窗口联动：各城市消费冠军与亚军】**  
   先按 `(u.city, u.user_id, u.user_name)` 统计每个用户的有效消费总额（`paid`，无消费记为 0），然后在**每个城市内部**按消费总额降序排名（使用 `DENSE_RANK()`），筛选出每个城市消费排名前 2 名的用户，同时附带该用户在城市内的消费占比。
3. **【时空场景：各区域车速最快的两条记录】**  
   基于 `vehicle_events` 表，过滤掉 `region_id IS NULL` 的数据，使用窗口函数找出**每个区域 `speed` 最高的前 2 条事件记录**（如果速度一样，按 `event_time DESC` 优先）。

---

## 四、参考答案与错因解析

> [!tip]- 点击展开本节参考答案与前置热身答案
>
> ### 「零、前置知识热身」答案
> 1. `FROM users u1 JOIN users u2 ON u1.city = u2.city AND u1.user_id < u2.user_id`。
> 2. 参考 SQL：
>
> ```sql
> SELECT o1.user_id, o1.order_id, o1.amount
> FROM orders o1
> WHERE o1.status = 'paid'
>   AND NOT EXISTS (
>       SELECT 1 FROM orders o2
>       WHERE o2.status = 'paid'
>         AND o2.user_id = o1.user_id
>         AND (o2.amount > o1.amount
>              OR (o2.amount = o1.amount AND o2.order_id > o1.order_id))
>   );
> ```
>
> ### 题 1 参考答案
> ```sql
> WITH ranked AS (
>     SELECT
>         user_id,
>         order_id,
>         order_time,
>         amount,
>         ROW_NUMBER() OVER (
>             PARTITION BY user_id
>             ORDER BY order_time DESC, order_id DESC
>         ) AS rn
>     FROM orders
>     WHERE status = 'paid'
> )
> SELECT user_id, order_id, order_time, amount
> FROM ranked
> WHERE rn = 1
> ORDER BY user_id;
> ```
>
> ### 题 2 参考答案
> ```sql
> WITH user_city_amt AS (
>     SELECT
>         u.city,
>         u.user_id,
>         u.user_name,
>         COALESCE(SUM(o.amount), 0) AS paid_amt
>     FROM users u
>     LEFT JOIN orders o ON u.user_id = o.user_id AND o.status = 'paid'
>     GROUP BY u.city, u.user_id, u.user_name
> ),
> city_ranked AS (
>     SELECT
>         city,
>         user_id,
>         user_name,
>         paid_amt,
>         SUM(paid_amt) OVER (PARTITION BY city) AS city_total_amt,
>         DENSE_RANK() OVER (PARTITION BY city ORDER BY paid_amt DESC) AS rnk
>     FROM user_city_amt
> )
> SELECT
>     city,
>     user_id,
>     user_name,
>     paid_amt,
>     rnk,
>     CASE
>         WHEN city_total_amt = 0 THEN 0
>         ELSE ROUND(paid_amt * 100.0 / city_total_amt, 2)
>     END AS city_share_pct
> FROM city_ranked
> WHERE rnk <= 2
> ORDER BY city, rnk, user_id;
> ```
> - **亮点**：注意最后 `CASE WHEN city_total_amt = 0 THEN 0` 防除零保护（广州总消费为 0，直接除会报错 `division by zero`！）。这是工程上非常重要的防御式 SQL 习惯。
>
> ### 题 3 参考答案
> ```sql
> WITH ranked_events AS (
>     SELECT
>         region_id,
>         event_id,
>         vehicle_id,
>         event_time,
>         speed,
>         ROW_NUMBER() OVER (
>             PARTITION BY region_id
>             ORDER BY speed DESC, event_time DESC
>         ) AS rn
>     FROM vehicle_events
>     WHERE region_id IS NOT NULL
> )
> SELECT region_id, event_id, vehicle_id, event_time, speed, rn
> FROM ranked_events
> WHERE rn <= 2
> ORDER BY region_id, rn;
> ```
