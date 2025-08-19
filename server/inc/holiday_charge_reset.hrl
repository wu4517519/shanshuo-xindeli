%%----------------------------------------------------
%% 新春限购重置
%%
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-define(M_HOLIDAY_CHARGE_RESET_VER, 1).     %% 新春限购重置版本号

%% 角色触发礼包
-record(m_holiday_charge_reset, {
    ver = ?M_HOLIDAY_CHARGE_RESET_VER
    ,period = 0             %% 周期
    ,end_time = 0           %% 结束时间
    ,old_data_list = []           %% 旧数据[{Period, [{name, data} | ...]} | ...]


    ,ext = []               %% 杂项
}).
