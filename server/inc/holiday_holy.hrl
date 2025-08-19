%%----------------------------------------------------
% 活动boss
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-define(M_HOLIDAY_HOLY_VER, 1).     %% 版本号

%% 活动boss
-record(m_holiday_holy, {
    ver = ?M_HOLIDAY_HOLY_VER
    ,period = 0          %% 当前的周期id
    ,open_time = 0       %% 当前阶段开启时间
    ,week_time = 0       %% 周刷新时间戳
    ,month_time = 0      %% 月刷新时间戳

    ,limit_day = []      %% 天购买情况
    ,limit_week = []     %% 周购买情况
    ,limit_month = []    %% 月购买情况

    ,limit_all = []      %% 永久限购情况
}).