%%----------------------------------------------------
%  周卡
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------

-define(M_WEEK_CARD_VER, 1).  %% 角色周卡数据版本号
-define(WEEK_CARD_VER, 1).    %% 周卡版本

%% 角色基金信息
-record(m_week_card, {
    ver = ?M_WEEK_CARD_VER
    ,next_id = 1  %% 下一个ID
    ,list = []    %% 周卡列表
}).

-record(week_card, {
    ver = ?WEEK_CARD_VER
    ,id = 0            %% 独立ID
    ,week_id = 0       %% 周卡类型ID
    ,start_time = 0    %% 开始时间
    ,end_time = 0      %% 结束时间
    ,gain_num = 0      %% 当前已领的天数
}).