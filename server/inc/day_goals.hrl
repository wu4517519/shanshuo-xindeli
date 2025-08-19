%%----------------------------------------------------
%  七日目标活动数据
%% @author liufenglin
%%----------------------------------------------------

-define(day_goals, 3).  %% 版本号
-define(grow_data, 2).  %% 版本号

-define(day_goals_award_welfare, 1).    %% 福利奖励
-define(day_goals_award_grow1, 2).       %% 成长目标
-define(day_goals_award_grow2, 3).       %% 成长目标
-define(day_goals_award_price, 4).      %% 半价购买
-define(day_goals_award_finish, 5).     %% 全目标奖励

-define(day_goals_period_1, 1).      %% 周期1-7天
-define(day_goals_period_2, 2).      %% 周期8-14天
-define(day_goals_period_3, 3).      %% 周期15-21天
-define(day_goals_period_4, 4).      %% 周期22-28天
-define(day_goals_period_7, 7).      %% 周期43-49天

-define(limit_day_goals_charge_date , day_goals_data:get_const(limit_day_goals_charge_date)).      %% 特殊处理去掉第一期累充 这个时间之后开的新服

%% 角色章节副本相关
-record(m_day_goals, {
    ver = ?day_goals
    %% 结束时间
    ,end_time = 0     ::non_neg_integer()
    %% 总目标达成数
    ,num = 0         :: non_neg_integer()
    %% 福利奖励
    ,welfare_list = []       :: list()
    %% 成长目标
    ,grow_list = []       :: list()
    %% 半价购买
    ,price_list = []       :: list()
    %% 全目标奖励
    ,finish_list = []  ::list()
    %% 周期数
    ,period = 1  ::list()
    %% 周期内充值累计
    ,charge = 0  ::list()
    %% 旧期数数据
    ,old_data = []
    %% 周期第几天
    ,period_day = 0
    %% 新成长目标
    ,new_grow_list = []
    %% 等级奖励
    ,lev_reward = []
    %% 新目标旧期数据
    ,old_data2 = []
}).

-record(grow_data, {
    ver = ?grow_data
    %% 天数
    ,day = 0     ::non_neg_integer()
    %% 成长目标ID
    ,goal_id = 0     ::non_neg_integer()
    %% 状态
    ,status = 0     ::non_neg_integer()
    %% 当前目标达成数
    ,condition = 0         :: non_neg_integer()
    %% 等级限制
    ,lev = 0       :: non_neg_integer()
    %% 成长目标
    ,progress = []       :: list()
    %% 目标奖励
    ,target_type = 1  :: non_neg_integer()
}).
