%%----------------------------------------------------
% 订阅特权
%% @author linguohui
%%----------------------------------------------------

-define(SUBSCRIBER_VER, 2).

%% 角色数据
-record(m_subscriber, {
    %%订阅特权版本号
    ver = ?SUBSCRIBER_VER           ::pos_integer()
    %%特权id  0表示没有
    ,id = 0                         ::pos_integer()
    %% 购买时间戳
    ,buy_unixtime = 0               ::pos_integer()
    %%已奖励天数
    ,reward_days = 0                ::pos_integer()
    %%是否显示红点
    ,is_point = ?true               ::pos_integer()
}).
