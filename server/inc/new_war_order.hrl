%%----------------------------------------------------
%% 新版战令（个人时间）
%%
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------

-define(M_NEW_WAR_ORDER, 1).  %% 新版战令数据版本号

%% 角色无尽信息
-record(m_new_war_order, {
    ver = ?M_NEW_WAR_ORDER
    ,period = 0        %% 周期数
    ,period_day = 0    %% 周期第几天
    ,period_lev = 0    %% 周期开始时的角色等级
    ,day_lev = 0    %% 今天开始时的角色等级
    ,week_lev = 0    %% 本周开始时的角色等级
    ,start_time = 0      %% 本期的开始时间
    ,end_time = 0      %% 本期的结束时间
    ,rmb_status = 0    %% 是否已激活付费奖励特权
    ,quest_list = []   %% 任务列表
    ,card = []         %% 进阶卡购买情况
    ,lev_reward = []   %% 等级奖励{Id, 普通奖励是否领取, 付费奖励是否领取}
}).

-record(new_war_order_data, {
    %% 成长目标ID
    goal_id = 0     ::non_neg_integer()
    %% 周期
    ,period = 0
    %% 任务类型
    ,quest_type = 0
    %% 天数
    ,day = 0     ::non_neg_integer()
    %% 注册天数下限
    ,min_day = 0     ::non_neg_integer()
    %% 注册天数上限
    ,max_day = 0     ::non_neg_integer()
    %% 等级下限
    ,min_lev = 0     ::non_neg_integer()
    %% 等级上限
    ,max_lev = 0     ::non_neg_integer()
    %% 状态
    ,status = 0     ::non_neg_integer()
    %% 当前目标达成数
    ,condition = 0         :: non_neg_integer()
    %% 成长目标
    ,progress = []       :: list()
    %% 奖励
    ,award = []
    %% 目标奖励
    ,target_type = 1  :: non_neg_integer()
}).