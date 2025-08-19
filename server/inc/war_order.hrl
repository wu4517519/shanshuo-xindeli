%%----------------------------------------------------
%  战令
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------

-define(M_WAR_ORDER, 1).  %% 副本基础数据版本号

%% 角色无尽信息
-record(m_war_order, {
    ver = ?M_WAR_ORDER
    ,period = 0        %% 周期数
    ,period_day = 0    %% 周期第几天
    ,end_time = 0      %% 本期的结束时间
    ,rmb_status = 0    %% 是否已激活付费奖励特权
    ,exp_status = 0 %% 本日额外经验包领取状态
    ,exp_num = 0    %% 本周期额外经验包已领取数量
    ,quest_list = []   %% 任务列表
    ,card = []         %% 进阶卡购买情况
    ,lev_reward = []   %% 等级奖励{Id, 普通奖励是否领取, 付费奖励是否领取}
}).

-record(war_order_data, {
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
    %% 状态
    ,status = 0     ::non_neg_integer()
    %% 当前目标达成数
    ,condition = 0         :: non_neg_integer()
    %% 等级限制
    ,lev = 0       :: non_neg_integer()
    %% 成长目标
    ,progress = []       :: list()
    %% 奖励
    ,award = []
    %% 目标奖励
    ,target_type = 1  :: non_neg_integer()
}).