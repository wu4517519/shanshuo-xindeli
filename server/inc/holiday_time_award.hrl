%%----------------------------------------------------
%% 定时领奖（神明的新春祝福）
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------

%% 版本号
-define(M_HOLIDAY_TIME_AWARD_VER, 1).  %% 基础数据版本号

%% 新回归活动
-record(m_holiday_time_award, {
    ver = ?M_HOLIDAY_TIME_AWARD_VER
    ,camp_id = 0                 %% camp_id
    
    ,today_id = 0              %% 今日的对话英雄id
    ,id_list = []          %% 出现过的英雄对话id列表[Id | ...]

    ,ext = []                    %% 杂项

}).

