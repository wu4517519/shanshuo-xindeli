%%----------------------------------------------------
%% 积天豪礼
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------

-include("common.hrl").

-define(m_holiday_accumulate_ver, 2).       %% 版本号

%% 新积天豪礼角色数据
-record(m_holiday_accumulate, {
    ver = ?m_holiday_accumulate_ver      %% 版本号
    ,period = 1                          %% 周期
    ,flag = 0                            %% 是否需要同步活动奖励数据
    ,award = []                          %% 奖励
    ,day = 1                             %% 当前已领取的天数
    ,day_state = 0                       %% 今日是否已领取
    ,ext = []                            %% 额外参数
    ,ole_data = []                       %% 旧数据
}).

