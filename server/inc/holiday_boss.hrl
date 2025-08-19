%%----------------------------------------------------
% 活动boss
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-define(M_HOLIDAY_BOSS_VER, 1).     %% 版本号

%% 活动boss
-record(m_holiday_boss, {
    ver = ?M_HOLIDAY_BOSS_VER
    ,camp_id = 0        %% 当前活动id

    ,count = 0          %% 今日挑战次数
    ,buy_count = 0      %% 今日挑战次数

    ,order_id = 1       %% 关卡id
    ,score = 0          %% 积分

    ,boss_hp = []       %% 当前怪物血量信息[{id, hp, hp_max}]
    ,boss_score = 0     %% 当前关卡已获取积分

    ,awards = []        %% 已领取奖励信息

    ,old_info = []      %% 历史活动数据
}).