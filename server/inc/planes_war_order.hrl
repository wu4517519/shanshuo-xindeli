%%----------------------------------------------------
%% 位面战令
%%
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-define(M_PLANES_WAR_ORDER, 1).     %% 位面战令版本号


%% 角色段位赛战令信息
-record(m_planes_war_order, {
    ver = ?M_PLANES_WAR_ORDER
    ,period = 0        %% 周期数
    ,period_day = 0    %% 周期第几天
    ,end_time = 0      %% 本期的结束时间
    ,score = 0      %% 积分
    ,rmb_status = 0    %% 是否已激活付费奖励特权
    ,card = []         %% 进阶卡购买情况
    ,lev_reward = []   %% 等级奖励{Id, 普通奖励是否领取, 付费奖励是否领取}
    ,start_time = 0      %% 本期的开始时间
    ,ext = []               %% 附加参数
}).
