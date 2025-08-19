%%----------------------------------------------------
% 新活动boss
%% @author
%%----------------------------------------------------
-define(M_HOLIDAY_BOSS_NEW_VER, 1).     %% 版本号

-define(holiday_boss_new_reward_not, 0).  %% 未激活
-define(holiday_boss_new_reward_act, 1).  %% 已激活
-define(holiday_boss_new_reward_take, 2). %% 可领取

-define(holiday_boss_new_every_order_num, 15). %% 每个难度的关卡数量

%% 活动boss
-record(m_holiday_boss_new, {
    ver = ?M_HOLIDAY_BOSS_NEW_VER
    ,camp_id = 0        %% 当前活动id

    ,count = 0          %% 今日挑战次数
    ,buy_count = 0      %% 今日购买挑战次数

    ,round = 0         %% 当前的轮次
    ,difficulty = 0     %% 当前难度id
    ,order_id = 1       %% 关卡id
    , last_rest_round = 0  %% 上次重置的轮次
    ,round_endtime = 0  %% 轮次结束时间
    ,round_combat = 0   %% 本轮挑战次数
    ,round_boss = 0     %% 本轮BOSS次数
    ,round_reward_status = 0  %% 本轮领取状态

    ,boss_hp = []       %% 当前怪物血量信息[{id, hp, hp_max}]
    ,partner_used = []  %% 伙伴已使用次数[{id, num}]
    ,partner_lock = []  %% 锁住的属性

    ,old_info = []      %% 历史活动数据
}).