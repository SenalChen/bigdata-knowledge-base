-- =====================================================================
-- SQL 专业训练模块：统一业务沙盒建表与测试数据
-- 兼容方言：PostgreSQL / DuckDB / SQLite 3.25+
-- 使用方式：在本地工具或 DB Fiddle 中全选执行，即可运行 01~10 全部专题案例与练习
-- =====================================================================

DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS user_login_logs;
DROP TABLE IF EXISTS users;
DROP TABLE IF EXISTS vehicle_events;

-- 1. 用户表
CREATE TABLE users (
    user_id    INT PRIMARY KEY,
    user_name  VARCHAR(50),
    city       VARCHAR(50),
    reg_date   DATE,
    channel    VARCHAR(30)
);

INSERT INTO users (user_id, user_name, city, reg_date, channel) VALUES
(1, '张三', '北京', '2026-10-01', '自然流量'),
(2, '李四', '上海', '2026-10-01', '信息流'),
(3, '王五', '北京', '2026-10-02', '自然流量'),
(4, '赵六', '深圳', '2026-10-03', '老带新'),
(5, '钱七', '上海', '2026-10-04', NULL),
(6, '孙八', '北京', '2026-10-05', '信息流'),
(7, '周九', '广州', '2026-10-06', '老带新');

-- 2. 订单表（含 paid/cancelled/refunded 状态，及 NULL 金额边界）
CREATE TABLE orders (
    order_id   INT PRIMARY KEY,
    user_id    INT,
    order_time TIMESTAMP,
    amount     DECIMAL(10, 2),
    status     VARCHAR(20) -- 'paid', 'cancelled', 'refunded'
);

INSERT INTO orders (order_id, user_id, order_time, amount, status) VALUES
(101, 1, '2026-10-01 10:00:00', 120.00, 'paid'),
(102, 1, '2026-10-02 14:20:00', 80.00,  'paid'),
(103, 1, '2026-10-05 09:15:00', 200.00, 'refunded'),
(104, 2, '2026-10-01 11:30:00', 300.00, 'paid'),
(105, 2, '2026-10-03 18:00:00', 50.00,  'cancelled'),
(106, 2, '2026-10-04 20:10:00', 150.00, 'paid'),
(107, 3, '2026-10-02 16:45:00', 90.00,  'paid'),
(108, 3, '2026-10-06 12:00:00', 210.00, 'paid'),
(109, 4, '2026-10-03 10:05:00', 500.00, 'paid'),
(110, 4, '2026-10-04 10:10:00', 100.00, 'paid'),
(111, 5, '2026-10-05 21:00:00', NULL,   'cancelled'),
(112, 6, '2026-10-06 08:30:00', 60.00,  'paid');
-- 注意：user_id=7 (周九) 没有任何订单！可用于测试 LEFT JOIN 与反连接

-- 3. 订单明细表（一个订单对应多条明细，用于演示 JOIN 扇出/金额翻倍陷阱）
CREATE TABLE order_items (
    item_id    INT PRIMARY KEY,
    order_id   INT,
    category   VARCHAR(30),
    qty        INT,
    unit_price DECIMAL(10, 2)
);

INSERT INTO order_items (item_id, order_id, category, qty, unit_price) VALUES
(1001, 101, '数码', 1, 100.00),
(1002, 101, '配件', 1, 20.00),
(1003, 102, '图书', 2, 40.00),
(1004, 104, '数码', 1, 300.00),
(1005, 106, '家居', 3, 50.00),
(1006, 107, '图书', 3, 30.00),
(1007, 108, '数码', 1, 150.00),
(1008, 108, '配件', 2, 30.00),
(1009, 109, '家居', 2, 250.00),
(1010, 110, '图书', 5, 20.00),
(1011, 112, '配件', 2, 30.00);

-- 4. 用户登录日志表（含同日多次登录、连续登录、断档再登录，用于去重与 Gap-and-Islands）
CREATE TABLE user_login_logs (
    log_id     INT PRIMARY KEY,
    user_id    INT,
    login_date DATE,
    device     VARCHAR(20)
);

INSERT INTO user_login_logs (log_id, user_id, login_date, device) VALUES
(1,  1, '2026-10-01', 'iOS'),
(2,  1, '2026-10-01', 'Web'),     -- 同天重复登录
(3,  1, '2026-10-02', 'iOS'),
(4,  1, '2026-10-03', 'Android'), -- 用户1：10-01~10-03 连续3天
(5,  1, '2026-10-05', 'iOS'),     -- 断档1天
(6,  1, '2026-10-06', 'iOS'),     -- 用户1：10-05~10-06 连续2天
(7,  2, '2026-10-01', 'Web'),
(8,  2, '2026-10-02', 'Web'),     -- 用户2：10-01~10-02 连续2天（注册次日留存）
(9,  2, '2026-10-04', 'iOS'),
(10, 3, '2026-10-02', 'Android'),
(11, 3, '2026-10-04', 'Android'), -- 注册第3天回访，无次日留存
(12, 4, '2026-10-03', 'iOS'),
(13, 4, '2026-10-04', 'iOS'),
(14, 4, '2026-10-05', 'iOS'),
(15, 4, '2026-10-06', 'iOS'),     -- 用户4：10-03~10-06 连续4天
(16, 6, '2026-10-05', 'Web');

-- 5. 车辆位置事件表（衔接你的时空大数据与 Flink 区域热度项目）
CREATE TABLE vehicle_events (
    event_id    VARCHAR(20) PRIMARY KEY,
    vehicle_id  VARCHAR(20),
    region_id   VARCHAR(20),
    event_time  TIMESTAMP,
    speed       INT
);

INSERT INTO vehicle_events (event_id, vehicle_id, region_id, event_time, speed) VALUES
('e01', 'V1', 'R_A', '2026-10-01 10:00:05', 40),
('e02', 'V2', 'R_A', '2026-10-01 10:00:20', 35),
('e03', 'V1', 'R_A', '2026-10-01 10:00:45', 42), -- V1 在同区域同分钟第2次上报
('e04', 'V3', 'R_B', '2026-10-01 10:00:50', 60),
('e05', 'V1', 'R_B', '2026-10-01 10:01:10', 55), -- V1 进入 R_B
('e06', 'V2', 'R_A', '2026-10-01 10:01:30', 30),
('e07', 'V4', NULL,  '2026-10-01 10:01:40', 20), -- 脏数据：region_id 为空
('e08', 'V3', 'R_B', '2026-10-01 10:02:05', 0),
('e09', 'V2', 'R_C', '2026-10-01 10:02:15', 48);
